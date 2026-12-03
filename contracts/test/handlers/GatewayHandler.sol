// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {PaymentGateway} from "../../src/PaymentGateway.sol";

/// @notice El fuzzer llama a estas funciones en cualquier orden.
contract GatewayHandler is Test {
    IERC20 public token;
    PaymentGateway public gw;
    address public owner;

    address[] public payers;
    address[] public merchants;

    // variables fantasma: llevan la cuenta en paralelo al contrato
    uint256 public totalPaid;
    uint256 public totalWithdrawn;
    uint256 private _nonce;

    constructor(IERC20 token_, PaymentGateway gw_, address owner_) {
        token = token_;
        gw = gw_;
        owner = owner_;
        payers.push(makeAddr("payer1"));
        payers.push(makeAddr("payer2"));
        payers.push(makeAddr("payer3"));
        merchants.push(makeAddr("merchant1"));
        merchants.push(makeAddr("merchant2"));
    }

    function payersLength() external view returns (uint256) {
        return payers.length;
    }

    function merchantsLength() external view returns (uint256) {
        return merchants.length;
    }

    function pay(uint256 payerSeed, uint256 merchantSeed, uint256 amount) external {
        address payer = payers[payerSeed % payers.length];
        address merchant = merchants[merchantSeed % merchants.length];
        amount = bound(amount, 1, 1_000_000e18);

        deal(address(token), payer, token.balanceOf(payer) + amount);
        vm.startPrank(payer);
        token.approve(address(gw), amount);
        gw.pay(merchant, amount, keccak256(abi.encode(++_nonce)));
        vm.stopPrank();
        totalPaid += amount;
    }

    function withdraw(uint256 merchantSeed) external {
        address merchant = merchants[merchantSeed % merchants.length];
        uint256 amount = gw.pending(merchant);
        if (amount == 0) return;
        vm.prank(merchant);
        gw.withdraw();
        totalWithdrawn += amount;
    }

    function withdrawFees() external {
        uint256 amount = gw.accruedFees();
        if (amount == 0) return;
        vm.prank(owner);
        gw.withdrawFees(owner);
        totalWithdrawn += amount;
    }
}