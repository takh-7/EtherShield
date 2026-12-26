// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {EIP712} from "@openzeppelin/contracts/utils/cryptography/EIP712.sol";

contract FixedSigVault is EIP712 {
    bytes32 public constant CLAIM_TYPEHASH =
        keccak256("Claim(address to,uint256 amount,uint256 nonce,uint256 deadline)");
    address public immutable signer;
    mapping(address => uint256) public nonces;

    event Claimed(address indexed to, uint256 amount, uint256 nonce);

    constructor(address _signer) payable EIP712("EtherShield", "1") {
        require(_signer != address(0), "zero address");
        signer = _signer;
    }

    function hashClaim(address to, uint256 amount, uint256 nonce, uint256 deadline) public view returns (bytes32) {
        return _hashTypedDataV4(keccak256(abi.encode(CLAIM_TYPEHASH, to, amount, nonce, deadline)));
    }

    function claim(address payable to, uint256 amount, uint256 deadline, bytes calldata sig) external {
        require(block.timestamp <= deadline, "expired");
        uint256 nonce = nonces[to]++;
        require(ECDSA.recover(hashClaim(to, amount, nonce, deadline), sig) == signer, "bad signature");
        emit Claimed(to, amount, nonce);
        (bool ok,) = to.call{value: amount}("");
        require(ok, "transfer failed");
    }
}
