// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console2} from "forge-std/Script.sol";
import {ProvenanceRegistry} from "../src/ProvenanceRegistry.sol";

/// @notice Deploy ProvenanceRegistry.
/// @dev    The private key is read from the environment, never hardcoded.
///         On Base Sepolia: fund the address with testnet ETH first (faucet),
///         then: forge script script/DeployProvenance.s.sol --rpc-url $BASE_SEPOLIA_RPC_URL --broadcast
contract DeployProvenance is Script {
    function run() external returns (ProvenanceRegistry registry) {
        uint256 pk = vm.envUint("DEPLOYER_PRIVATE_KEY");
        vm.startBroadcast(pk);
        registry = new ProvenanceRegistry();
        vm.stopBroadcast();
        console2.log("ProvenanceRegistry deployed at:", address(registry));
    }
}
