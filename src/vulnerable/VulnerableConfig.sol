// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

/// @notice LAB ONLY - missing access control (CWE-284)
contract VulnerableConfig {
    address public treasury;
    uint256 public feeBps;

    constructor(address _treasury) {
        treasury = _treasury;
        feeBps = 100;
    }

    // BUG: anyone can change critical parameters
    function setTreasury(address _treasury) external {
        treasury = _treasury;
    }

    function setFee(uint256 _feeBps) external {
        feeBps = _feeBps;
    }
}
