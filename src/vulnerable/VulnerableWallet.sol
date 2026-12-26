// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

/// @notice LAB ONLY - tx.origin authentication (SWC-115)
contract VulnerableWallet {
    address public owner;

    constructor() payable {
        owner = msg.sender;
    }

    function transfer(address payable to, uint256 amount) external {
        // BUG: tx.origin is the first signer of the call chain, not the direct caller
        require(tx.origin == owner, "not owner");
        (bool ok,) = to.call{value: amount}("");
        require(ok, "transfer failed");
    }

    receive() external payable {}
}
