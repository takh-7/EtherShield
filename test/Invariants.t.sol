// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {FixedVault} from "../src/fixed/FixedVault.sol";
import {FixedAuction} from "../src/fixed/FixedAuction.sol";

/// @dev Performs random but meaningful actions with 3 actors
contract Handler is Test {
    FixedVault public vault;
    FixedAuction public auction;
    address[3] public actors = [address(0xA11CE), address(0xB0B), address(0xCA201)];

    constructor(FixedVault v, FixedAuction a) {
        vault = v;
        auction = a;
    }

    function deposit(uint256 i, uint256 amount) external {
        address u = actors[i % 3];
        amount = bound(amount, 1, 10 ether);
        vm.deal(u, amount);
        vm.prank(u);
        vault.deposit{value: amount}();
    }

    function withdraw(uint256 i) external {
        vm.prank(actors[i % 3]);
        vault.withdraw();
    }

    function bid(uint256 i, uint256 extra) external {
        address u = actors[i % 3];
        uint256 amount = auction.highestBid() + bound(extra, 1, 1 ether);
        vm.deal(u, amount);
        vm.prank(u);
        auction.bid{value: amount}();
    }

    function refund(uint256 i) external {
        vm.prank(actors[i % 3]);
        auction.withdraw();
    }
}

contract InvariantTest is Test {
    FixedVault vault;
    FixedAuction auction;
    Handler h;

    function setUp() public {
        vault = new FixedVault();
        auction = new FixedAuction();
        h = new Handler(vault, auction);
        targetContract(address(h));
    }

    function invariant_VaultSolvent() public view {
        uint256 sum;
        for (uint256 i; i < 3; i++) sum += vault.balances(h.actors(i));
        assertEq(address(vault).balance, sum);
    }

    function invariant_AuctionSolvent() public view {
        uint256 sum = auction.highestBid();
        for (uint256 i; i < 3; i++) sum += auction.pendingReturns(h.actors(i));
        assertEq(address(auction).balance, sum);
    }
}
