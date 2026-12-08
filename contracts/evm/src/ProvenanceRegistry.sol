// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title  ProvenanceRegistry
/// @notice Minimal, dependency-free, append-only provenance for creative works.
///         Records an immutable fingerprint of a work (content hash), the hash of
///         its metadata (e.g. a `.vis.provenance.json` sidecar), the creator, a
///         URI, and the block timestamp. No admin keys, no upgrade path, no funds.
/// @dev    Safe to deploy to any EVM chain, including Base / Base Sepolia.
///         One record per unique contentHash, so re-running a worker is idempotent.
contract ProvenanceRegistry {
    struct Record {
        address creator;
        bytes32 contentHash;
        bytes32 metadataHash;
        uint64 timestamp;
        string uri;
    }

    /// @notice 1-based id that the next registration will receive.
    uint256 public nextId = 1;

    mapping(uint256 => Record) private _records;

    /// @notice contentHash => provenance id (0 means not registered).
    mapping(bytes32 => uint256) public idByContentHash;

    event ProvenanceRegistered(
        uint256 indexed id,
        address indexed creator,
        bytes32 indexed contentHash,
        bytes32 metadataHash,
        string uri,
        uint64 timestamp
    );

    error EmptyContentHash();
    error AlreadyRegistered(bytes32 contentHash);
    error UnknownRecord(uint256 id);

    /// @notice Register provenance for a work. One record per unique contentHash.
    /// @param contentHash  fingerprint of the work bytes (e.g. sha256)
    /// @param metadataHash fingerprint of the metadata sidecar (bytes32(0) if none)
    /// @param uri          where the work/metadata lives (ipfs:// or https://)
    /// @return id          the 1-based provenance id
    function register(bytes32 contentHash, bytes32 metadataHash, string calldata uri)
        external
        returns (uint256 id)
    {
        if (contentHash == bytes32(0)) revert EmptyContentHash();
        if (idByContentHash[contentHash] != 0) revert AlreadyRegistered(contentHash);

        id = nextId++;
        // block.timestamp fits uint64 for any realistic chain lifetime
        // forge-lint: disable-next-line(unsafe-typecast)
        uint64 ts = uint64(block.timestamp);
        _records[id] = Record({
            creator: msg.sender,
            contentHash: contentHash,
            metadataHash: metadataHash,
            timestamp: ts,
            uri: uri
        });
        idByContentHash[contentHash] = id;

        emit ProvenanceRegistered(id, msg.sender, contentHash, metadataHash, uri, ts);
    }

    /// @notice Fetch a provenance record by id.
    function get(uint256 id) external view returns (Record memory record) {
        record = _records[id];
        if (record.creator == address(0)) revert UnknownRecord(id);
    }

    /// @notice Whether a contentHash has been registered.
    function exists(bytes32 contentHash) external view returns (bool) {
        return idByContentHash[contentHash] != 0;
    }
}
