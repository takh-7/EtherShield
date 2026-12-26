// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

contract FixedVault is ReentrancyGuard {
    mapping(address => uint256) public balances;

    event Deposited(address indexed user, uint256 amount);
    event Withdrawn(address indexed user, uint256 amount);

    function deposit() external payable {
        balances[msg.sender] += msg.value;
        emit Deposited(msg.sender, msg.value);
    }

    function withdraw() external nonReentrant {
        uint256 amount = balances[msg.sender];          // Checks
        require(amount > 0, "no balance");
        balances[msg.sender] = 0;                       // Effects
        emit Withdrawn(msg.sender, amount);
        (bool ok,) = msg.sender.call{value: amount}(""); // Interactions
        require(ok, "transfer failed");
    }
}
