// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

contract ManagedTreasuryVault {
    error AlreadyInitialized();
    error EtherTransferFailed();
    error InvalidAmount();
    error NotAuthorized();
    error VaultPaused();
    error ZeroAddress();

    address public owner;
    address public operator;
    address public payoutAddress;
    string public vaultName;
    string public metadataURI;
    bool public initialized;
    bool public paused;

    event DepositReceived(address indexed sender, uint256 amount, uint256 newBalance);
    event Initialized(
        address indexed owner,
        address indexed operator,
        address indexed payoutAddress,
        string vaultName,
        string metadataURI
    );
    event MetadataURIUpdated(string newMetadataURI);
    event OperatorUpdated(address indexed newOperator);
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event PauseStatusUpdated(bool paused);
    event PayoutAddressUpdated(address indexed newPayoutAddress);
    event Withdrawal(address indexed recipient, uint256 amount);

    modifier onlyOwner() {
        _onlyOwner();
        _;
    }

    modifier onlyOwnerOrOperator() {
        _onlyOwnerOrOperator();
        _;
    }

    modifier whenNotPaused() {
        _whenNotPaused();
        _;
    }

    receive() external payable {
        emit DepositReceived(msg.sender, msg.value, address(this).balance);
    }

    function initialize(
        address owner_,
        address operator_,
        address payoutAddress_,
        string calldata vaultName_,
        string calldata metadataUri_
    ) external {
        if (initialized) revert AlreadyInitialized();
        if (owner_ == address(0) || payoutAddress_ == address(0)) revert ZeroAddress();

        owner = owner_;
        operator = operator_ == address(0) ? owner_ : operator_;
        payoutAddress = payoutAddress_;
        vaultName = vaultName_;
        metadataURI = metadataUri_;
        initialized = true;

        emit Initialized(owner, operator, payoutAddress, vaultName_, metadataUri_);
    }

    function pause() external onlyOwnerOrOperator {
        paused = true;
        emit PauseStatusUpdated(true);
    }

    function unpause() external onlyOwner {
        paused = false;
        emit PauseStatusUpdated(false);
    }

    function setOperator(address newOperator) external onlyOwner {
        if (newOperator == address(0)) revert ZeroAddress();
        operator = newOperator;
        emit OperatorUpdated(newOperator);
    }

    function setPayoutAddress(address newPayoutAddress) external onlyOwner {
        if (newPayoutAddress == address(0)) revert ZeroAddress();
        payoutAddress = newPayoutAddress;
        emit PayoutAddressUpdated(newPayoutAddress);
    }

    function setMetadataURI(string calldata newMetadataURI) external onlyOwner {
        metadataURI = newMetadataURI;
        emit MetadataURIUpdated(newMetadataURI);
    }

    function transferOwnership(address newOwner) external onlyOwner {
        if (newOwner == address(0)) revert ZeroAddress();
        address previousOwner = owner;
        owner = newOwner;
        emit OwnershipTransferred(previousOwner, newOwner);
    }

    function withdraw(address payable recipient, uint256 amount) external onlyOwner whenNotPaused {
        _sendValue(recipient, amount);
    }

    function sweepToPayout(uint256 amount) external onlyOwnerOrOperator whenNotPaused {
        _sendValue(payable(payoutAddress), amount);
    }

    function version() external pure returns (string memory) {
        return "1.0.0";
    }

    function _sendValue(address payable recipient, uint256 amount) internal {
        if (recipient == address(0)) revert ZeroAddress();
        if (amount == 0 || amount > address(this).balance) revert InvalidAmount();

        (bool success, ) = recipient.call{value: amount}("");
        if (!success) revert EtherTransferFailed();

        emit Withdrawal(recipient, amount);
    }

    function _onlyOwner() internal view {
        if (msg.sender != owner) revert NotAuthorized();
    }

    function _onlyOwnerOrOperator() internal view {
        if (msg.sender != owner && msg.sender != operator) revert NotAuthorized();
    }

    function _whenNotPaused() internal view {
        if (paused) revert VaultPaused();
    }
}
