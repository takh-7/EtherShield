// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

/// @notice Commit-reveal: the commitment is bound to the sender's address
contract FixedPuzzle {
    struct Commit {
        bytes32 hash;
        uint256 blockNumber;
    }

    bytes32 public immutable answerHash;
    bool public solved;
    mapping(address => Commit) public commits;

    event Committed(address indexed player);
    event Solved(address indexed winner, uint256 reward);

    constructor(bytes32 _answerHash) payable {
        answerHash = _answerHash;
    }

    function commit(bytes32 hash) external {
        commits[msg.sender] = Commit(hash, block.number);
        emit Committed(msg.sender);
    }

    function reveal(string calldata answer, bytes32 salt) external {
        require(!solved, "already solved");
        Commit memory c = commits[msg.sender];
        require(c.blockNumber != 0 && block.number > c.blockNumber, "commit first");
        require(c.hash == keccak256(abi.encode(msg.sender, answer, salt)), "bad reveal");
        require(keccak256(bytes(answer)) == answerHash, "wrong answer");
        solved = true;
        uint256 reward = address(this).balance;
        emit Solved(msg.sender, reward);
        (bool ok,) = msg.sender.call{value: reward}("");
        require(ok, "transfer failed");
    }
}
