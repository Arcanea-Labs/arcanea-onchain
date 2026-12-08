// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {ProvenanceRegistry} from "../src/ProvenanceRegistry.sol";

contract ProvenanceRegistryTest is Test {
    ProvenanceRegistry internal reg;

    address internal alice = address(0xA11CE);
    address internal bob = address(0xB0B);

    bytes32 internal constant H1 = keccak256("work-1");
    bytes32 internal constant H2 = keccak256("work-2");
    bytes32 internal constant META = keccak256("metadata-1");

    function setUp() public {
        reg = new ProvenanceRegistry();
    }

    function testRegisterAssignsIncrementingIdsAndStoresFields() public {
        vm.prank(alice);
        uint256 id1 = reg.register(H1, META, "ipfs://work-1");

        vm.prank(bob);
        uint256 id2 = reg.register(H2, META, "ipfs://work-2");

        assertEq(id1, 1);
        assertEq(id2, 2);
        assertEq(reg.nextId(), 3);

        ProvenanceRegistry.Record memory r = reg.get(1);
        assertEq(r.creator, alice);
        assertEq(r.contentHash, H1);
        assertEq(r.metadataHash, META);
        assertEq(r.uri, "ipfs://work-1");
        assertGt(r.timestamp, 0);
    }

    function testExistsAndIdByContentHash() public {
        assertFalse(reg.exists(H1));
        vm.prank(alice);
        uint256 id = reg.register(H1, META, "ipfs://work-1");
        assertTrue(reg.exists(H1));
        assertEq(reg.idByContentHash(H1), id);
    }

    function testRevertOnDuplicateContentHash() public {
        vm.prank(alice);
        reg.register(H1, META, "ipfs://work-1");
        vm.expectRevert(abi.encodeWithSelector(ProvenanceRegistry.AlreadyRegistered.selector, H1));
        vm.prank(bob);
        reg.register(H1, META, "ipfs://dupe");
    }

    function testRevertOnEmptyContentHash() public {
        vm.expectRevert(ProvenanceRegistry.EmptyContentHash.selector);
        reg.register(bytes32(0), META, "ipfs://x");
    }

    function testRevertGetUnknownId() public {
        vm.expectRevert(abi.encodeWithSelector(ProvenanceRegistry.UnknownRecord.selector, uint256(99)));
        reg.get(99);
    }

    function testFuzzRegister(bytes32 hash, address creator, string calldata uri) public {
        vm.assume(hash != bytes32(0));
        vm.prank(creator);
        uint256 id = reg.register(hash, META, uri);
        assertEq(id, 1);
        assertTrue(reg.exists(hash));
        assertEq(reg.idByContentHash(hash), id);
    }
}
