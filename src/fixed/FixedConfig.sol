// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";

contract FixedConfig is AccessControl {
    bytes32 public constant TREASURY_ROLE = keccak256("TREASURY_ROLE");
    bytes32 public constant FEE_ROLE = keccak256("FEE_ROLE");
    uint256 public constant MAX_FEE_BPS = 1_000; // 10 %

    address public treasury;
    uint256 public feeBps;

    event TreasuryChanged(address indexed oldTreasury, address indexed newTreasury);
    event FeeChanged(uint256 oldFee, uint256 newFee);

    constructor(address admin, address _treasury) {
        require(admin != address(0) && _treasury != address(0), "zero address");
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(TREASURY_ROLE, admin);
        _grantRole(FEE_ROLE, admin);
        treasury = _treasury;
        feeBps = 100;
    }

    function setTreasury(address _treasury) external onlyRole(TREASURY_ROLE) {
        require(_treasury != address(0), "zero address");
        emit TreasuryChanged(treasury, _treasury);
        treasury = _treasury;
    }

    function setFee(uint256 _feeBps) external onlyRole(FEE_ROLE) {
        require(_feeBps <= MAX_FEE_BPS, "fee too high");
        emit FeeChanged(feeBps, _feeBps);
        feeBps = _feeBps;
    }
}
