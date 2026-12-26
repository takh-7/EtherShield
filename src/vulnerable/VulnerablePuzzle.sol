// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

/// @notice LAB ONLY - front-running / MEV (SWC-114)
contract VulnerablePuzzle {
    bytes32 public immutable answerHash;
    bool public solved;

    constructor(bytes32 _answerHash) payable {
        answerHash = _answerHash;
    }

    function solve(string calldata answer) external {
        require(!solved, "already solved");
        // BUG: the answer is readable in the mempool; the first tx mined wins
        require(keccak256(bytes(answer)) == answerHash, "wrong answer");
        solved = true;
        (bool ok,) = msg.sender.call{value: address(this).balance}("");
        require(ok, "transfer failed");
    }
}
