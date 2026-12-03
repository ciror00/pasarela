// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console} from "forge-std/Script.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {PaymentGateway, IReceiptNFT} from "../src/PaymentGateway.sol";
import {PaymentReceipt} from "../src/PaymentReceipt.sol";

contract DeployGateway is Script {
    function run() external returns (PaymentGateway gw) {
        address owner = vm.envAddress("OWNER_ADDRESS");
        address tokenAddr = vm.envAddress("TOKEN_ADDRESS");
        address receiptAddr = vm.envAddress("RECEIPT_ADDRESS");

        vm.startBroadcast();
        gw = new PaymentGateway(IERC20(tokenAddr), IReceiptNFT(receiptAddr), owner, 250);
        PaymentReceipt(receiptAddr).setMinter(address(gw));
        PaymentReceipt(receiptAddr).setReceiptURI("ipfs://bafkreig3dmgvshfi7ehdspqnv3xor2rzpvmjeh4ll6msc2hfrk4u5rruvq"); // tu CID del Lab 3
        vm.stopBroadcast();

        console.log("PaymentGateway:", address(gw));
    }
}