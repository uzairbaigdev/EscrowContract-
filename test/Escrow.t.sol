// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {Escrow} from "../src/Escrow.sol";

contract RejectEther {
    fallback() external payable {
        revert("no ETH accepted");
    }
}

contract EscrowTest is Test {
    Escrow private escrow;
    address private buyer = makeAddr("buyer");
    address payable private seller = payable(makeAddr("seller"));
    uint256 private constant AMOUNT = 1 ether;

    function setUp() public {
        vm.prank(buyer);
        escrow = new Escrow(seller, AMOUNT);
        vm.deal(buyer, 5 ether);
    }

    function testConstructorSetsPartiesAmountAndStatus() public view {
        assertEq(escrow.buyer(), buyer);
        assertEq(escrow.seller(), seller);
        assertEq(escrow.agreedAmount(), AMOUNT);
        assertEq(uint256(escrow.status()), uint256(Escrow.Status.AwaitingDeposit));
    }

    function testBuyerDepositsExactAmountAndGetterReportsBalance() public {
        vm.prank(buyer);
        escrow.deposit{value: AMOUNT}();

        (address actualBuyer, address actualSeller, uint256 agreed, Escrow.Status state, uint256 balance) =
            escrow.getEscrowDetails();
        assertEq(actualBuyer, buyer);
        assertEq(actualSeller, seller);
        assertEq(agreed, AMOUNT);
        assertEq(uint256(state), uint256(Escrow.Status.Funded));
        assertEq(balance, AMOUNT);
    }

    function testRejectsDepositFromNonBuyer() public {
        vm.deal(seller, AMOUNT);
        vm.prank(seller);
        vm.expectRevert(Escrow.NotBuyer.selector);
        escrow.deposit{value: AMOUNT}();
    }

    function testRejectsIncorrectDepositAmount() public {
        vm.prank(buyer);
        vm.expectRevert(abi.encodeWithSelector(Escrow.IncorrectDeposit.selector, AMOUNT, AMOUNT - 1));
        escrow.deposit{value: AMOUNT - 1}();
    }

    function testBuyerConfirmationReleasesPaymentToSeller() public {
        _deposit();
        uint256 sellerBalanceBefore = seller.balance;

        vm.prank(buyer);
        escrow.confirmDelivery();

        assertEq(seller.balance, sellerBalanceBefore + AMOUNT);
        assertEq(address(escrow).balance, 0);
        assertEq(uint256(escrow.status()), uint256(Escrow.Status.Released));
    }

    function testNonBuyerCannotConfirmDelivery() public {
        _deposit();

        vm.prank(seller);
        vm.expectRevert(Escrow.NotBuyer.selector);
        escrow.confirmDelivery();
    }

    function testSellerCanRefundBuyerWhileFunded() public {
        _deposit();
        uint256 buyerBalanceBefore = buyer.balance;

        vm.prank(seller);
        escrow.refundBuyer();

        assertEq(buyer.balance, buyerBalanceBefore + AMOUNT);
        assertEq(address(escrow).balance, 0);
        assertEq(uint256(escrow.status()), uint256(Escrow.Status.Refunded));
    }

    function testNonSellerCannotRefund() public {
        _deposit();

        vm.prank(buyer);
        vm.expectRevert(Escrow.NotSeller.selector);
        escrow.refundBuyer();
    }

    function testCannotReleaseOrRefundTwice() public {
        _deposit();
        vm.prank(buyer);
        escrow.confirmDelivery();

        vm.prank(buyer);
        vm.expectRevert(abi.encodeWithSelector(Escrow.InvalidStatus.selector, Escrow.Status.Released));
        escrow.confirmDelivery();

        vm.prank(seller);
        vm.expectRevert(abi.encodeWithSelector(Escrow.InvalidStatus.selector, Escrow.Status.Released));
        escrow.refundBuyer();
    }

    function testSellerPaymentRevertKeepsEscrowFunded() public {
        RejectEther rejectingSeller = new RejectEther();
        vm.prank(buyer);
        Escrow rejectingEscrow = new Escrow(payable(address(rejectingSeller)), AMOUNT);
        vm.deal(buyer, AMOUNT);
        vm.prank(buyer);
        rejectingEscrow.deposit{value: AMOUNT}();

        vm.prank(buyer);
        vm.expectRevert(Escrow.TransferFailed.selector);
        rejectingEscrow.confirmDelivery();

        assertEq(uint256(rejectingEscrow.status()), uint256(Escrow.Status.Funded));
        assertEq(address(rejectingEscrow).balance, AMOUNT);
    }

    function testDirectEtherTransferIsRejected() public {
        vm.prank(buyer);
        (bool success,) = address(escrow).call{value: 1 wei}("");

        assertFalse(success);
        assertEq(address(escrow).balance, 0);
    }

    function _deposit() private {
        vm.prank(buyer);
        escrow.deposit{value: AMOUNT}();
    }
}
