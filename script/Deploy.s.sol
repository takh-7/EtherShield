// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Script, console} from "forge-std/Script.sol";
import "../src/vulnerable/VulnerableVault.sol";
import "../src/fixed/FixedVault.sol";
import "../src/vulnerable/VulnerableConfig.sol";
import "../src/fixed/FixedConfig.sol";
import {VulnerableWallet} from "../src/vulnerable/VulnerableWallet.sol";
import {FixedWallet} from "../src/fixed/FixedWallet.sol";
import {VulnerableSigVault} from "../src/vulnerable/VulnerableSigVault.sol";
import {FixedSigVault} from "../src/fixed/FixedSigVault.sol";
import {VulnerablePuzzle} from "../src/vulnerable/VulnerablePuzzle.sol";
import {FixedPuzzle} from "../src/fixed/FixedPuzzle.sol";
import {VulnerableAuction} from "../src/vulnerable/VulnerableAuction.sol";
import {FixedAuction} from "../src/fixed/FixedAuction.sol";

/// @notice Local deployment only (chainId 31337)
contract Deploy is Script {
    function run() external {
        require(block.chainid == 31337, "local network only");
        vm.startBroadcast();
        address me = msg.sender;
        bytes32 answer = keccak256("ethershield");
        console.log("VulnerableVault   ", address(new VulnerableVault()));
        console.log("FixedVault        ", address(new FixedVault()));
        console.log("VulnerableConfig  ", address(new VulnerableConfig(me)));
        console.log("FixedConfig       ", address(new FixedConfig(me, me)));
        console.log("VulnerableWallet  ", address(new VulnerableWallet()));
        console.log("FixedWallet       ", address(new FixedWallet()));
        // These four can only receive ETH in their constructor, so they are funded here (fake ETH)
        console.log("VulnerableSigVault", address(new VulnerableSigVault{value: 3 ether}(me)));
        console.log("FixedSigVault     ", address(new FixedSigVault{value: 3 ether}(me)));
        console.log("VulnerablePuzzle  ", address(new VulnerablePuzzle{value: 3 ether}(answer)));
        console.log("FixedPuzzle       ", address(new FixedPuzzle{value: 3 ether}(answer)));
        console.log("VulnerableAuction ", address(new VulnerableAuction()));
        console.log("FixedAuction      ", address(new FixedAuction()));
        vm.stopBroadcast();
    }
}
