// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script} from "forge-std/Script.sol";
import {Escrow} from "../src/Escrow.sol";

/// @notice Deploys an Escrow with the broadcasting account as buyer.
contract DeployEscrowScript is Script {
    function run() external returns (Escrow escrow) {
        address payable seller = payable(vm.envAddress("ESCROW_SELLER"));
        uint256 amount = vm.envUint("ESCROW_AMOUNT");

        vm.startBroadcast();
        escrow = new Escrow(seller, amount);
        vm.stopBroadcast();
    }
}
