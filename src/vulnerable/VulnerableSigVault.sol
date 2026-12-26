// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {MessageHashUtils} from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";

/// @notice LAB ONLY - signature replay (SWC-121)
contract VulnerableSigVault {
    address public immutable signer;

    constructor(address _signer) payable {
        signer = _signer;
    }

    function claim(address payable to, uint256 amount, bytes calldata sig) external {
        // BUG: no nonce, no expiry, no chainId, no contract address
        bytes32 digest = MessageHashUtils.toEthSignedMessageHash(keccak256(abi.encodePacked(to, amount)));
        require(ECDSA.recover(digest, sig) == signer, "bad signature");
        (bool ok,) = to.call{value: amount}("");
        require(ok, "transfer failed");
    }
}
