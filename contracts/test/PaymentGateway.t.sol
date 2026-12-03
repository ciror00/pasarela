// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IERC20Errors} from "@openzeppelin/contracts/interfaces/draft-IERC6093.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {PagoToken} from "../src/PagoToken.sol";
import {PaymentReceipt} from "../src/PaymentReceipt.sol";
import {PaymentGateway, IReceiptNFT} from "../src/PaymentGateway.sol";

contract PaymentGatewayTest is Test {
    PagoToken token;
    PaymentReceipt nft;
    PaymentGateway gw;

    address owner = makeAddr("owner");
    address merchant = makeAddr("merchant");
    address alice = makeAddr("alice");
    string constant URI = "ipfs://bafyExampleCid";
    bytes32 constant PERMIT_TYPEHASH =
        keccak256("Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)");

    function setUp() public {
        token = new PagoToken(owner, 0);
        nft = new PaymentReceipt(owner);
        gw = new PaymentGateway(token, IReceiptNFT(address(nft)), owner, 250); // 2,5 %
        vm.startPrank(owner);
        nft.setMinter(address(gw));
        nft.setReceiptURI(URI);
        vm.stopPrank();
        deal(address(token), alice, 1_000e18);
    }

    // ---------- helpers ----------

    function _approveAndPay(address payer, uint256 amount, bytes32 ref) internal returns (uint256 id) {
        vm.startPrank(payer);
        token.approve(address(gw), amount);
        id = gw.pay(merchant, amount, ref);
        vm.stopPrank();
    }

    function _signPermit(uint256 pk, address signer, uint256 value, uint256 deadline)
        internal
        view
        returns (uint8, bytes32, bytes32)
    {
        bytes32 structHash =
            keccak256(abi.encode(PERMIT_TYPEHASH, signer, address(gw), value, token.nonces(signer), deadline));
        bytes32 digest = keccak256(abi.encodePacked("\x19\x01", token.DOMAIN_SEPARATOR(), structHash));
        return vm.sign(pk, digest);
    }

    // ---------- pago ----------

    function test_pay_creditsMerchantAndMintsReceipt() public {
        uint256 id = _approveAndPay(alice, 100e18, "order-1");
        assertEq(nft.ownerOf(id), alice);
        assertEq(nft.tokenURI(id), URI);
        assertEq(gw.pending(merchant), 97.5e18);
        assertEq(gw.accruedFees(), 2.5e18);
        assertTrue(gw.paid("order-1"));
    }

    function test_pay_emitsPaymentReceived() public {
        vm.startPrank(alice);
        token.approve(address(gw), 100e18);
        vm.expectEmit(true, true, true, true, address(gw));
        emit PaymentGateway.PaymentReceived("order-1", alice, merchant, 100e18, 2.5e18, 0);
        gw.pay(merchant, 100e18, "order-1");
        vm.stopPrank();
    }

    function test_pay_revertsWithoutAllowance() public {
        vm.prank(alice);
        vm.expectRevert(
            abi.encodeWithSelector(IERC20Errors.ERC20InsufficientAllowance.selector, address(gw), 0, 100e18)
        );
        gw.pay(merchant, 100e18, "order-1");
    }

    function test_pay_revertsOnDuplicateOrder() public {
        _approveAndPay(alice, 100e18, "order-1");
        vm.startPrank(alice);
        token.approve(address(gw), 100e18);
        vm.expectRevert(abi.encodeWithSelector(PaymentGateway.OrderAlreadyPaid.selector, bytes32("order-1")));
        gw.pay(merchant, 100e18, "order-1");
        vm.stopPrank();
    }

    function test_pay_revertsOnZeroAmount() public {
        vm.prank(alice);
        vm.expectRevert(PaymentGateway.ZeroAmount.selector);
        gw.pay(merchant, 0, "order-1");
    }

    function test_pay_revertsOnZeroMerchant() public {
        vm.prank(alice);
        vm.expectRevert(PaymentGateway.ZeroAddress.selector);
        gw.pay(address(0), 100e18, "order-1");
    }

    // ---------- retiros ----------

    function test_withdraw_paysMerchantOnce() public {
        _approveAndPay(alice, 100e18, "order-1");

        vm.prank(merchant);
        gw.withdraw();
        assertEq(token.balanceOf(merchant), 97.5e18);
        assertEq(gw.pending(merchant), 0);

        vm.prank(merchant);
        vm.expectRevert(PaymentGateway.NothingToWithdraw.selector);
        gw.withdraw();
    }

    function test_withdrawFees_sendsFeesToOwner() public {
        _approveAndPay(alice, 100e18, "order-1");
        vm.prank(owner);
        gw.withdrawFees(owner);
        assertEq(token.balanceOf(owner), 2.5e18);
        assertEq(gw.accruedFees(), 0);
    }

    function test_withdrawFees_revertsWhenEmpty() public {
        vm.prank(owner);
        vm.expectRevert(PaymentGateway.NothingToWithdraw.selector);
        gw.withdrawFees(owner);
    }

    // ---------- pausa y acceso ----------

    function test_pay_revertsWhenPaused() public {
        vm.prank(owner);
        gw.pause();
        vm.startPrank(alice);
        token.approve(address(gw), 100e18);
        vm.expectRevert(Pausable.EnforcedPause.selector);
        gw.pay(merchant, 100e18, "order-1");
        vm.stopPrank();
    }

    function test_setFeeBps_onlyOwner() public {
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, alice));
        gw.setFeeBps(100);
    }

    function test_setFeeBps_revertsAboveMax() public {
        vm.prank(owner);
        vm.expectRevert(abi.encodeWithSelector(PaymentGateway.FeeTooHigh.selector, uint256(1_001), uint256(1_000)));
        gw.setFeeBps(1_001);
    }

    function test_nft_onlyMinterCanMint() public {
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(PaymentReceipt.NotMinter.selector, alice));
        nft.mintReceipt(alice);
    }

    // ---------- constructor (para el coverage de ramas) ----------

    function test_constructor_revertsOnZeroToken() public {
        vm.expectRevert(PaymentGateway.ZeroAddress.selector);
        new PaymentGateway(IERC20(address(0)), IReceiptNFT(address(nft)), owner, 250);
    }

    function test_constructor_revertsOnFeeTooHigh() public {
        vm.expectRevert(abi.encodeWithSelector(PaymentGateway.FeeTooHigh.selector, uint256(1_001), uint256(1_000)));
        new PaymentGateway(token, IReceiptNFT(address(nft)), owner, 1_001);
    }

    // ---------- permit y tiempo ----------

    function test_payWithPermit_works() public {
        (address signer, uint256 pk) = makeAddrAndKey("signer");
        deal(address(token), signer, 100e18);
        uint256 deadline = block.timestamp + 1 hours;
        (uint8 v, bytes32 r, bytes32 s) = _signPermit(pk, signer, 100e18, deadline);

        vm.prank(signer);
        uint256 id = gw.payWithPermit(merchant, 100e18, "order-p", deadline, v, r, s);

        assertEq(nft.ownerOf(id), signer);
        assertEq(gw.pending(merchant), 97.5e18);
    }

    function test_payWithPermit_failsWhenExpired() public {
        (address signer, uint256 pk) = makeAddrAndKey("signer");
        deal(address(token), signer, 100e18);
        uint256 deadline = block.timestamp + 1 hours;
        (uint8 v, bytes32 r, bytes32 s) = _signPermit(pk, signer, 100e18, deadline);

        vm.warp(deadline + 1); // la firma vence

        // el permit falla dentro del try/catch y el pago cae en transferFrom
        vm.prank(signer);
        vm.expectRevert(
            abi.encodeWithSelector(IERC20Errors.ERC20InsufficientAllowance.selector, address(gw), 0, 100e18)
        );
        gw.payWithPermit(merchant, 100e18, "order-p", deadline, v, r, s);
    }

    // ---------- fuzz ----------

    function testFuzz_pay_splitsAmountExactly(uint256 amount, uint16 feeBps) public {
        amount = bound(amount, 1, 1_000e18);
        feeBps = uint16(bound(feeBps, 0, gw.MAX_FEE_BPS()));

        vm.prank(owner);
        gw.setFeeBps(feeBps);
        _approveAndPay(alice, amount, "order-fuzz");

        assertEq(gw.pending(merchant) + gw.accruedFees(), amount);
        assertEq(token.balanceOf(address(gw)), amount);
    }

    function testFuzz_withdraw_onlyOwnBalance(address stranger) public {
        vm.assume(stranger != merchant);
        _approveAndPay(alice, 100e18, "order-1");

        vm.prank(stranger);
        vm.expectRevert(PaymentGateway.NothingToWithdraw.selector);
        gw.withdraw();
    }
}