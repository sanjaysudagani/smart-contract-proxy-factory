// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ManagedTreasuryVault} from "../src/ManagedTreasuryVault.sol";
import {SmartContractProxyFactory} from "../src/SmartContractProxyFactory.sol";

interface Vm {
    function deal(address who, uint256 newBalance) external;
}

contract Actor {
    receive() external payable {}

    function createClone(
        SmartContractProxyFactory factory,
        address implementation,
        bytes calldata initData,
        string calldata label
    ) external returns (address) {
        return factory.createClone(implementation, initData, label);
    }

    function createCloneDeterministic(
        SmartContractProxyFactory factory,
        address implementation,
        bytes32 userSalt,
        bytes calldata initData,
        string calldata label
    ) external returns (address) {
        return factory.createCloneDeterministic(implementation, userSalt, initData, label);
    }

    function sweep(address payable vault, uint256 amount) external {
        ManagedTreasuryVault(vault).sweepToPayout(amount);
    }

    function pause(address payable vault) external {
        ManagedTreasuryVault(vault).pause();
    }

    function reinitialize(
        address payable vault,
        address owner_,
        address operator_,
        address payoutAddress_,
        string calldata vaultName_,
        string calldata metadataUri_
    ) external {
        ManagedTreasuryVault(vault).initialize(owner_, operator_, payoutAddress_, vaultName_, metadataUri_);
    }

    function registerImplementation(
        SmartContractProxyFactory factory,
        address implementation,
        string calldata name,
        string calldata version
    ) external {
        factory.registerImplementation(implementation, name, version);
    }
}

contract SmartContractProxyFactoryTest {
    Vm private constant VM = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    function testOwnerCanRegisterImplementationAndDeployClone() external {
        SmartContractProxyFactory factory = new SmartContractProxyFactory();
        ManagedTreasuryVault implementation = new ManagedTreasuryVault();

        factory.registerImplementation(address(implementation), "Managed Treasury Vault", "1.0.0");

        bytes memory initData = abi.encodeCall(
            ManagedTreasuryVault.initialize,
            (address(this), address(0), address(0xBEEF), "Ops Treasury", "ipfs://ops-vault")
        );

        address clone = factory.createClone(address(implementation), initData, "ops-vault");
        ManagedTreasuryVault vault = ManagedTreasuryVault(payable(clone));

        require(factory.knownClones(clone), "clone not tracked");
        require(vault.owner() == address(this), "owner mismatch");
        require(vault.operator() == address(this), "operator mismatch");
        require(vault.payoutAddress() == address(0xBEEF), "payout mismatch");
        require(keccak256(bytes(vault.vaultName())) == keccak256(bytes("Ops Treasury")), "name mismatch");
    }

    function testDeterministicPredictionMatchesDeployedAddress() external {
        SmartContractProxyFactory factory = new SmartContractProxyFactory();
        ManagedTreasuryVault implementation = new ManagedTreasuryVault();
        Actor creator = new Actor();

        factory.registerImplementation(address(implementation), "Managed Treasury Vault", "1.0.0");

        bytes32 userSalt = keccak256("team-alpha");
        bytes memory initData = abi.encodeCall(
            ManagedTreasuryVault.initialize,
            (address(this), address(creator), address(0xCAFE), "Team Alpha", "ipfs://team-alpha")
        );

        address predicted = factory.predictCloneAddress(address(implementation), address(creator), userSalt);
        address actual = creator.createCloneDeterministic(
            factory,
            address(implementation),
            userSalt,
            initData,
            "team-alpha"
        );

        require(predicted == actual, "prediction mismatch");
    }

    function testEachCloneKeepsIndependentState() external {
        SmartContractProxyFactory factory = new SmartContractProxyFactory();
        ManagedTreasuryVault implementation = new ManagedTreasuryVault();
        Actor operator = new Actor();
        Actor payout = new Actor();

        factory.registerImplementation(address(implementation), "Managed Treasury Vault", "1.0.0");

        address cloneA = factory.createClone(
            address(implementation),
            abi.encodeCall(
                ManagedTreasuryVault.initialize,
                (address(this), address(operator), address(payout), "Vault A", "ipfs://a")
            ),
            "vault-a"
        );
        address cloneB = factory.createClone(
            address(implementation),
            abi.encodeCall(
                ManagedTreasuryVault.initialize,
                (address(this), address(0), address(0x1234), "Vault B", "ipfs://b")
            ),
            "vault-b"
        );

        VM.deal(address(this), 5 ether);
        (bool depositA, ) = payable(cloneA).call{value: 2 ether}("");
        (bool depositB, ) = payable(cloneB).call{value: 1 ether}("");
        require(depositA && depositB, "deposit failed");

        operator.sweep(payable(cloneA), 1 ether);

        require(address(payout).balance == 1 ether, "payout not updated");
        require(address(cloneA).balance == 1 ether, "clone A balance mismatch");
        require(address(cloneB).balance == 1 ether, "clone B balance changed");
    }

    function testDisabledImplementationCannotDeployClones() external {
        SmartContractProxyFactory factory = new SmartContractProxyFactory();
        ManagedTreasuryVault implementation = new ManagedTreasuryVault();

        factory.registerImplementation(address(implementation), "Managed Treasury Vault", "1.0.0");
        factory.setImplementationStatus(address(implementation), false);

        (bool success, ) = address(factory).call(
            abi.encodeWithSelector(
                SmartContractProxyFactory.createClone.selector,
                address(implementation),
                abi.encodeCall(
                    ManagedTreasuryVault.initialize,
                    (address(this), address(0), address(0xBEEF), "Blocked", "ipfs://blocked")
                ),
                "blocked"
            )
        );

        require(!success, "disabled implementation should revert");
    }

    function testVaultCannotBeInitializedTwice() external {
        SmartContractProxyFactory factory = new SmartContractProxyFactory();
        ManagedTreasuryVault implementation = new ManagedTreasuryVault();
        Actor attacker = new Actor();

        factory.registerImplementation(address(implementation), "Managed Treasury Vault", "1.0.0");

        address clone = factory.createClone(
            address(implementation),
            abi.encodeCall(
                ManagedTreasuryVault.initialize,
                (address(this), address(0), address(0xBEEF), "Immutable Init", "ipfs://immutable")
            ),
            "immutable-init"
        );

        (bool success, ) = address(attacker).call(
            abi.encodeWithSelector(
                Actor.reinitialize.selector,
                payable(clone),
                address(attacker),
                address(attacker),
                address(attacker),
                "Attacker Vault",
                "ipfs://attacker"
            )
        );

        require(!success, "reinitialize should fail");
    }

    function testOnlyOwnerCanRegisterImplementation() external {
        SmartContractProxyFactory factory = new SmartContractProxyFactory();
        ManagedTreasuryVault implementation = new ManagedTreasuryVault();
        Actor outsider = new Actor();

        (bool success, ) = address(outsider).call(
            abi.encodeWithSelector(
                Actor.registerImplementation.selector,
                factory,
                address(implementation),
                "Managed Treasury Vault",
                "1.0.0"
            )
        );
        require(!success, "unexpected success");

        factory.registerImplementation(address(implementation), "Managed Treasury Vault", "1.0.0");
        require(factory.implementationCount() == 1, "owner registration failed");
    }
}
