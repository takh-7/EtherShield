// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

/// @notice LAB ONLY - denial of service by failing external call (SWC-113)
contract VulnerableAuction {
    address public highestBidder;
    uint256 public highestBid;

    function bid() external payable {
        require(msg.value > highestBid, "bid too low");
        address previous = highestBidder;
        uint256 refund = highestBid;
        highestBidder = msg.sender;
        highestBid = msg.value;
        if (previous != address(0)) {
            // BUG: if the previous bidder rejects ETH, nobody can ever outbid
            (bool ok,) = previous.call{value: refund}("");
            require(ok, "refund failed");
        }
    }
}
