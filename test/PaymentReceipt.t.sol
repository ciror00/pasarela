// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {PaymentReceipt} from "../src/PaymentReceipt.sol";

contract PaymentReceiptTest is Test {
    PaymentReceipt receipt;
    address owner = makeAddr("owner");
    address minter = makeAddr("minter");
    address alice = makeAddr("alice");
    string constant URI = "ipfs://bafyExampleCid";

    function setUp() public {
        receipt = new PaymentReceipt(owner);
        vm.startPrank(owner);
        receipt.setMinter(minter);
        receipt.setReceiptURI(URI);
        vm.stopPrank();
    }

    function test_MinterMintsReceipt() public {
        vm.prank(minter);
        uint256 id = receipt.mintReceipt(alice);
        assertEq(id, 0);
        assertEq(receipt.ownerOf(0), alice);
        assertEq(receipt.tokenURI(0), URI);
    }

    function test_RevertWhen_NotMinter() public {
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(PaymentReceipt.NotMinter.selector, alice));
        receipt.mintReceipt(alice);
    }

    function test_RevertWhen_NonOwnerSetsMinter() public {
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, alice));
        receipt.setMinter(alice);
    }
}