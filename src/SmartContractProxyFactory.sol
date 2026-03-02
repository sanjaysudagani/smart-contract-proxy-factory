// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {CloneFactoryLib} from "./CloneFactoryLib.sol";

contract SmartContractProxyFactory {
    error EmptyName();
    error ImplementationNotEnabled(address implementation);
    error ImplementationNotRegistered(address implementation);
    error InitializationFailed(bytes reason);
    error NotOwner();
    error ZeroAddress();

    struct ImplementationInfo {
        bool registered;
        bool enabled;
        uint64 registeredAt;
        address registeredBy;
        string name;
        string version;
    }

    struct CloneRecord {
        address implementation;
        address creator;
        bytes32 userSalt;
        bool deterministic;
        uint64 createdAt;
        string label;
    }

    address public owner;

    mapping(address => ImplementationInfo) public implementations;
    mapping(address => CloneRecord) private cloneRecords;
    mapping(address => address[]) private clonesByImplementation;
    mapping(address => address[]) private clonesByCreator;
    mapping(address => bool) public knownClones;

    address[] private implementationList;
    address[] private allClones;

    event CloneDeployed(
        address indexed implementation,
        address indexed clone,
        address indexed creator,
        bool deterministic,
        bytes32 userSalt,
        string label
    );
    event ImplementationRegistered(
        address indexed implementation,
        string name,
        string version,
        address indexed registeredBy
    );
    event ImplementationStatusUpdated(address indexed implementation, bool enabled);
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    modifier onlyOwner() {
        _onlyOwner();
        _;
    }

    constructor() {
        owner = msg.sender;
        emit OwnershipTransferred(address(0), msg.sender);
    }

    function registerImplementation(
        address implementation,
        string calldata name,
        string calldata version
    ) external onlyOwner {
        if (implementation == address(0)) revert ZeroAddress();
        if (bytes(name).length == 0) revert EmptyName();

        ImplementationInfo storage info = implementations[implementation];
        if (!info.registered) {
            implementationList.push(implementation);
        }

        info.registered = true;
        info.enabled = true;
        info.registeredAt = uint64(block.timestamp);
        info.registeredBy = msg.sender;
        info.name = name;
        info.version = version;

        emit ImplementationRegistered(implementation, name, version, msg.sender);
    }

    function setImplementationStatus(address implementation, bool enabled) external onlyOwner {
        ImplementationInfo storage info = implementations[implementation];
        if (!info.registered) revert ImplementationNotRegistered(implementation);
        info.enabled = enabled;
        emit ImplementationStatusUpdated(implementation, enabled);
    }

    function transferOwnership(address newOwner) external onlyOwner {
        if (newOwner == address(0)) revert ZeroAddress();
        address previousOwner = owner;
        owner = newOwner;
        emit OwnershipTransferred(previousOwner, newOwner);
    }

    function createClone(
        address implementation,
        bytes calldata initData,
        string calldata label
    ) external returns (address instance) {
        _requireImplementationEnabled(implementation);

        instance = CloneFactoryLib.clone(implementation);
        _initialize(instance, initData);
        _recordClone(implementation, instance, msg.sender, bytes32(0), false, label);
    }

    function createCloneDeterministic(
        address implementation,
        bytes32 userSalt,
        bytes calldata initData,
        string calldata label
    ) external returns (address instance) {
        _requireImplementationEnabled(implementation);

        bytes32 scopedSalt = _scopedSalt(msg.sender, userSalt);
        instance = CloneFactoryLib.cloneDeterministic(implementation, scopedSalt);
        _initialize(instance, initData);
        _recordClone(implementation, instance, msg.sender, userSalt, true, label);
    }

    function predictCloneAddress(
        address implementation,
        address creator,
        bytes32 userSalt
    ) external view returns (address predicted) {
        if (creator == address(0)) revert ZeroAddress();
        _requireImplementationEnabled(implementation);
        predicted = CloneFactoryLib.predictDeterministicAddress(
            implementation,
            _scopedSalt(creator, userSalt),
            address(this)
        );
    }

    function getImplementationList() external view returns (address[] memory) {
        return implementationList;
    }

    function getClonesByImplementation(address implementation) external view returns (address[] memory) {
        return clonesByImplementation[implementation];
    }

    function getClonesByCreator(address creator) external view returns (address[] memory) {
        return clonesByCreator[creator];
    }

    function getCloneRecord(address clone) external view returns (CloneRecord memory) {
        return cloneRecords[clone];
    }

    function implementationCount() external view returns (uint256) {
        return implementationList.length;
    }

    function cloneCount() external view returns (uint256) {
        return allClones.length;
    }

    function _initialize(address instance, bytes calldata initData) internal {
        if (initData.length == 0) {
            return;
        }

        (bool success, bytes memory reason) = instance.call(initData);
        if (!success) revert InitializationFailed(reason);
    }

    function _recordClone(
        address implementation,
        address instance,
        address creator,
        bytes32 userSalt,
        bool deterministic,
        string calldata label
    ) internal {
        knownClones[instance] = true;
        cloneRecords[instance] = CloneRecord({
            implementation: implementation,
            creator: creator,
            userSalt: userSalt,
            deterministic: deterministic,
            createdAt: uint64(block.timestamp),
            label: label
        });
        clonesByImplementation[implementation].push(instance);
        clonesByCreator[creator].push(instance);
        allClones.push(instance);

        emit CloneDeployed(implementation, instance, creator, deterministic, userSalt, label);
    }

    function _requireImplementationEnabled(address implementation) internal view {
        ImplementationInfo storage info = implementations[implementation];
        if (!info.registered) revert ImplementationNotRegistered(implementation);
        if (!info.enabled) revert ImplementationNotEnabled(implementation);
    }

    function _scopedSalt(address creator, bytes32 userSalt) internal pure returns (bytes32 scopedSalt) {
        assembly {
            let ptr := mload(0x40)
            mstore(ptr, creator)
            mstore(add(ptr, 0x20), userSalt)
            scopedSalt := keccak256(ptr, 0x40)
        }
    }

    function _onlyOwner() internal view {
        if (msg.sender != owner) revert NotOwner();
    }
}
