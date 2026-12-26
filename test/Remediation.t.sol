// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {IAccessControl} from "@openzeppelin/contracts/access/IAccessControl.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {FixedVault} from "../src/fixed/FixedVault.sol";
import {FixedConfig} from "../src/fixed/FixedConfig.sol";
import {FixedWallet} from "../src/fixed/FixedWallet.sol";
import {FixedSigVault} from "../src/fixed/FixedSigVault.sol";
import {FixedPuzzle} from "../src/fixed/FixedPuzzle.sol";
import {FixedAuction} from "../src/fixed/FixedAuction.sol";
import "../src/attackers/Attackers.sol";

/// @notice Non-regression: the same attacks must now fail, legitimate use must still work
contract RemediationTest is Test {
    address alice = makeAddr("alice");
    address mallory = makeAddr("mallory");
    address signer;
    uint256 pk;

    function setUp() public {
        vm.deal(alice, 100 ether);
        vm.deal(mallory, 100 ether);
        (signer, pk) = makeAddrAndKey("labSigner");
    }

    function test_Fixed_Reentrancy() public {
        FixedVault vault = new FixedVault();
        vm.prank(alice);
        vault.deposit{value: 10 ether}();
        vm.startPrank(mallory);
        ReentrancyAttacker a = new ReentrancyAttacker(IVault(address(vault)));
        vm.expectRevert("transfer failed");
        a.attack{value: 1 ether}();
        vm.stopPrank();
        assertEq(address(vault).balance, 10 ether);
        vm.prank(alice);
        vault.withdraw();
        assertEq(alice.balance, 100 ether);
    }

    function test_Fixed_AccessControl() public {
        FixedConfig c = new FixedConfig(alice, alice);
        bytes32 role = c.TREASURY_ROLE();
        vm.prank(mallory);
        vm.expectRevert(abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, mallory, role));
        c.setTreasury(mallory);
        vm.prank(alice);
        c.setFee(200);
        assertEq(c.feeBps(), 200);
        vm.prank(alice);
        vm.expectRevert("fee too high");
        c.setFee(1_001);
    }

    function test_Fixed_TxOrigin() public {
        vm.prank(alice);
        FixedWallet wallet = new FixedWallet{value: 5 ether}();
        vm.prank(mallory);
        PhishingAttacker p = new PhishingAttacker(IWallet(address(wallet)));
        vm.prank(alice, alice);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, address(p)));
        p.claimAirdrop();
        assertEq(address(wallet).balance, 5 ether);
    }

    function _sign(FixedSigVault v, address to, uint256 amount, uint256 nonce, uint256 deadline)
        internal view returns (bytes memory)
    {
        (uint8 vv, bytes32 r, bytes32 s) = vm.sign(pk, v.hashClaim(to, amount, nonce, deadline));
        return abi.encodePacked(r, s, vv);
    }

    function test_Fixed_SignatureReplay() public {
        FixedSigVault v = new FixedSigVault{value: 5 ether}(signer);
        uint256 dl = block.timestamp + 1 hours;
        bytes memory sig = _sign(v, mallory, 1 ether, 0, dl);
        v.claim(payable(mallory), 1 ether, dl, sig);
        vm.expectRevert("bad signature");
        v.claim(payable(mallory), 1 ether, dl, sig);
        assertEq(address(v).balance, 4 ether);
    }

    function test_Fixed_SignatureExpired() public {
        FixedSigVault v = new FixedSigVault{value: 5 ether}(signer);
        uint256 dl = block.timestamp + 1 hours;
        bytes memory sig = _sign(v, mallory, 1 ether, 0, dl);
        vm.warp(dl + 1);
        vm.expectRevert("expired");
        v.claim(payable(mallory), 1 ether, dl, sig);
    }

    function test_Fixed_SignatureCrossContract() public {
        FixedSigVault v1 = new FixedSigVault{value: 5 ether}(signer);
        FixedSigVault v2 = new FixedSigVault{value: 5 ether}(signer);
        uint256 dl = block.timestamp + 1 hours;
        bytes memory sig = _sign(v1, mallory, 1 ether, 0, dl);
        vm.expectRevert("bad signature");
        v2.claim(payable(mallory), 1 ether, dl, sig);
    }

    function test_Fixed_FrontRunning() public {
        FixedPuzzle p = new FixedPuzzle{value: 3 ether}(keccak256("ethershield"));
        bytes32 salt = keccak256("alice-salt");
        bytes32 h = keccak256(abi.encode(alice, "ethershield", salt));
        vm.prank(alice);
        p.commit(h);
        vm.prank(mallory);
        p.commit(h); // copies the commitment: useless, it contains alice's address
        vm.roll(block.number + 1);
        vm.prank(mallory);
        vm.expectRevert("bad reveal");
        p.reveal("ethershield", salt);
        vm.prank(alice);
        p.reveal("ethershield", salt);
        assertEq(alice.balance, 103 ether);
    }

    function test_Fixed_SameBlockReveal() public {
        FixedPuzzle p = new FixedPuzzle{value: 3 ether}(keccak256("ethershield"));
        bytes32 salt = keccak256("alice-salt");
        vm.prank(alice);
        p.commit(keccak256(abi.encode(alice, "ethershield", salt)));
        vm.roll(block.number + 1);

        // mallory reads alice's pending reveal, then commits and reveals in the same block
        vm.startPrank(mallory);
        p.commit(keccak256(abi.encode(mallory, "ethershield", salt)));
        vm.expectRevert("commit first");
        p.reveal("ethershield", salt);
        vm.stopPrank();

        vm.prank(alice);
        p.reveal("ethershield", salt); // same block: alice committed earlier, so she still wins
        assertEq(alice.balance, 103 ether);
        assertEq(mallory.balance, 100 ether);
    }

    function test_Fixed_DoS() public {
        FixedAuction auction = new FixedAuction();
        DosAttacker d = new DosAttacker();
        vm.prank(mallory);
        d.attack{value: 1 ether}(IAuction(address(auction)));
        vm.prank(alice);
        auction.bid{value: 2 ether}();
        assertEq(auction.highestBidder(), alice);
        assertEq(auction.pendingReturns(address(d)), 1 ether);
    }

    function testFuzz_Vault_RoundTrip(uint96 amount) public {
        vm.assume(amount > 0);
        FixedVault vault = new FixedVault();
        vm.deal(alice, amount);
        vm.startPrank(alice);
        vault.deposit{value: amount}();
        vault.withdraw();
        vm.stopPrank();
        assertEq(alice.balance, amount);
        assertEq(address(vault).balance, 0);
    }

    function testFuzz_Config_StrangerRejected(address who, uint256 fee) public {
        vm.assume(who != alice);
        FixedConfig c = new FixedConfig(alice, alice);
        vm.prank(who);
        vm.expectRevert();
        c.setFee(fee);
        assertEq(c.feeBps(), 100);
    }
}
