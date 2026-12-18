// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title Escrow
/// @notice Holds a buyer's ETH and releases or refunds it under explicit party approvals.
contract Escrow {
    enum Status {
        AwaitingDeposit,
        Funded,
        Released,
        Refunded
    }

    address public immutable buyer;
    address payable public immutable seller;
    uint256 public immutable agreedAmount;
    Status public status;
    uint256 private _reentrancyStatus = 1;

    event Deposited(address indexed buyer, uint256 amount);
    event DeliveryConfirmed(address indexed buyer);
    event PaymentReleased(address indexed seller, uint256 amount);
    event RefundIssued(address indexed buyer, uint256 amount);

    error InvalidParty();
    error InvalidAmount();
    error IncorrectDeposit(uint256 expected, uint256 received);
    error InvalidStatus(Status currentStatus);
    error NotBuyer();
    error NotSeller();
    error TransferFailed();
    error ReentrantCall();

    modifier onlyBuyer() {
        if (msg.sender != buyer) revert NotBuyer();
        _;
    }

    modifier onlySeller() {
        if (msg.sender != seller) revert NotSeller();
        _;
    }

    modifier nonReentrant() {
        if (_reentrancyStatus != 1) revert ReentrantCall();
        _reentrancyStatus = 2;
        _;
        _reentrancyStatus = 1;
    }

    constructor(address payable seller_, uint256 agreedAmount_) {
        if (seller_ == address(0) || seller_ == msg.sender) revert InvalidParty();
        if (agreedAmount_ == 0) revert InvalidAmount();

        buyer = msg.sender;
        seller = seller_;
        agreedAmount = agreedAmount_;
        status = Status.AwaitingDeposit;
    }

    /// @notice Allows the buyer to deposit the exact agreed amount.
    function deposit() external payable onlyBuyer {
        if (status != Status.AwaitingDeposit) revert InvalidStatus(status);
        if (msg.value != agreedAmount) revert IncorrectDeposit(agreedAmount, msg.value);

        status = Status.Funded;
        emit Deposited(msg.sender, msg.value);
    }

    /// @notice Buyer confirms fulfillment and releases the escrowed payment to the seller.
    function confirmDelivery() external nonReentrant onlyBuyer {
        if (status != Status.Funded) revert InvalidStatus(status);

        status = Status.Released;
        uint256 amount = address(this).balance;
        emit DeliveryConfirmed(msg.sender);
        emit PaymentReleased(seller, amount);

        (bool success,) = seller.call{value: amount}("");
        if (!success) revert TransferFailed();
    }

    /// @notice Seller can cancel before buyer confirmation and return funds to buyer.
    function refundBuyer() external nonReentrant onlySeller {
        if (status != Status.Funded) revert InvalidStatus(status);

        status = Status.Refunded;
        uint256 amount = address(this).balance;
        emit RefundIssued(buyer, amount);

        (bool success,) = payable(buyer).call{value: amount}("");
        if (!success) revert TransferFailed();
    }

    /// @notice Returns the escrow parties, agreed amount, current status, and held balance.
    function getEscrowDetails()
        external
        view
        returns (address buyer_, address seller_, uint256 agreedAmount_, Status status_, uint256 balance_)
    {
        return (buyer, seller, agreedAmount, status, address(this).balance);
    }

    receive() external payable {
        revert IncorrectDeposit(agreedAmount, msg.value);
    }
}
