// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {PagoToken} from "../src/PagoToken.sol";
import {PaymentReceipt} from "../src/PaymentReceipt.sol";
import {PaymentGateway, IReceiptNFT} from "../src/PaymentGateway.sol";
import {GatewayHandler} from "./handlers/GatewayHandler.sol";

contract PaymentGatewayInvariantTest is Test {
    PagoToken token;
    PaymentReceipt nft;
    PaymentGateway gw;
    GatewayHandler handler;
    address owner = makeAddr("owner");

    function setUp() public {
        token = new PagoToken(owner, 0);
        nft = new PaymentReceipt(owner);
        gw = new PaymentGateway(token, IReceiptNFT(address(nft)), owner, 250);
        vm.startPrank(owner);
        nft.setMinter(address(gw));
        nft.setReceiptURI("ipfs://bafyExampleCid");
        vm.stopPrank();

        handler = new GatewayHandler(token, gw, owner);
        targetContract(address(handler)); // el fuzzer solo llama al handler
    }

    /// El balance del gateway es lo que entró menos lo que salió.
    function invariant_balanceMatchesAccounting() public view {
        assertEq(token.balanceOf(address(gw)), handler.totalPaid() - handler.totalWithdrawn());
    }

    /// El gateway tiene exactamente lo que debe: comisiones + saldo de cada comercio.
    function invariant_solvent() public view {
        uint256 owed = gw.accruedFees();
        for (uint256 i = 0; i < handler.merchantsLength(); i++) {
            owed += gw.pending(handler.merchants(i));
        }
        assertEq(token.balanceOf(address(gw)), owed);
    }
}