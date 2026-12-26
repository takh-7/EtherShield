// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

contract FixedWallet is Ownable {
    event Sent(address indexed to, uint256 amount);

    constructor() payable Ownable(msg.sender) {}

    function transfer(address payable to, uint256 amount) external onlyOwner {
        require(to != address(0), "zero address");
        emit Sent(to, amount);
        (bool ok,) = to.call{value: amount}("");
        require(ok, "transfer failed");
    }

    receive() external payable {}
}
