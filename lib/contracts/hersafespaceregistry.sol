// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title HerSafeSpaceRegistry
/// @notice Store immutable references (IPFS CIDs) to encrypted incident reports.
///         No PII or plaintext content is stored on-chain.
/// @dev Uses OpenZeppelin AccessControl for admin/authority roles.
import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/utils/Counters.sol";

contract HerSafeSpaceRegistry is AccessControl {
    using Counters for Counters.Counter;
    Counters.Counter private _reportIdCounter;

    bytes32 public constant AUTHORITY_ROLE = keccak256("AUTHORITY_ROLE");

    enum ReportStatus {
        Submitted,
        UnderReview,
        Escalated,
        Closed
    }

    struct Report {
        uint256 id;            // internal sequential id
        string cid;            // IPFS CID (encrypted payload)
        uint256 timestamp;     // block timestamp of submission
        uint256 jurisdiction;  // jurisdiction id (off-chain meaning)
        address submitter;     // the Ethereum address that submitted (may be relayer)
        bool anonymous;        // whether reporter requested anonymity
        bytes32 tags;          // optional tags (hashed) - e.g. keccak256("sexual")
        ReportStatus status;   // current status
    }

    // report storage
    mapping(uint256 => Report) private reports;
    // index of reports by jurisdiction
    mapping(uint256 => uint256[]) private reportsByJurisdiction;
    // total count accessible
    event ReportSubmitted(
        uint256 indexed reportId,
        uint256 indexed jurisdiction,
        address indexed submitter,
        string cid,
        bool anonymous,
        bytes32 tags,
        uint256 timestamp
    );

    // action events (authorities mark actions taken)
    event ActionTaken(
        uint256 indexed reportId,
        uint8 indexed actionCode,
        address indexed authority,
        string note,
        uint256 timestamp
    );

    // admin events
    event AuthorityGranted(address indexed account, address indexed grantedBy);
    event AuthorityRevoked(address indexed account, address indexed revokedBy);

    constructor(address initialAdmin) {
        require(initialAdmin != address(0), "admin addr zero");
        _grantRole(DEFAULT_ADMIN_ROLE, initialAdmin);
    }

    /// PUBLIC API

    /// @notice Submit a report reference (encrypted payload stored off-chain).
    /// @param cid IPFS CID (client-side must ensure payload encrypted)
    /// @param jurisdiction numeric id representing jurisdiction (mapped off-chain)
    /// @param tags 32-byte hashed tag (optional). e.g., bytes32(keccak256("sexual"))
    /// @param anonymous whether the reporter requested anonymity
    /// @return reportId internal numeric id assigned
    function submitReport(
        string calldata cid,
        uint256 jurisdiction,
        bytes32 tags,
        bool anonymous
    ) external returns (uint256) {
        require(bytes(cid).length > 0, "cid required");

        _reportIdCounter.increment();
        uint256 newId = _reportIdCounter.current();

        reports[newId] = Report({
            id: newId,
            cid: cid,
            timestamp: block.timestamp,
            jurisdiction: jurisdiction,
            submitter: msg.sender,
            anonymous: anonymous,
            tags: tags,
            status: ReportStatus.Submitted
        });

        reportsByJurisdiction[jurisdiction].push(newId);

        emit ReportSubmitted(newId, jurisdiction, msg.sender, cid, anonymous, tags, block.timestamp);

        return newId;
    }

    /// @notice Authorities call this to mark an action taken on a report.
    /// @param reportId internal report id
    /// @param actionCode small code representing action type (e.g., 1=acknowledged,2=investigationStarted,3=closed)
    /// @param note optional short note (non-sensitive) — avoid PII
    function markActionTaken(
        uint256 reportId,
        uint8 actionCode,
        string calldata note
    ) external onlyRole(AUTHORITY_ROLE) {
        require(reports[reportId].id != 0, "report not found");

        // Update status for simple codes (this is application-specific)
        if (actionCode == 3) {
            reports[reportId].status = ReportStatus.Closed;
        } else if (actionCode == 2) {
            reports[reportId].status = ReportStatus.UnderReview;
        } else if (actionCode == 4) {
            reports[reportId].status = ReportStatus.Escalated;
        }

        emit ActionTaken(reportId, actionCode, msg.sender, note, block.timestamp);
    }

    /// VIEWERS / GETTERS

    function getReportCount() external view returns (uint256) {
        return _reportIdCounter.current();
    }

    function getReport(uint256 reportId)
        external
        view
        returns (
            uint256 id,
            string memory cid,
            uint256 timestamp,
            uint256 jurisdiction,
            address submitter,
            bool anonymous,
            bytes32 tags,
            ReportStatus status
        )
    {
        Report storage r = reports[reportId];
        require(r.id != 0, "report not found");
        return (r.id, r.cid, r.timestamp, r.jurisdiction, r.submitter, r.anonymous, r.tags, r.status);
    }

    function getReportsByJurisdiction(uint256 jurisdiction) external view returns (uint256[] memory) {
        return reportsByJurisdiction[jurisdiction];
    }

    /// ADMIN / AUTHORITY MANAGEMENT

    /// @notice Grant AUTHORITY_ROLE to an account
    function grantAuthority(address account) external onlyRole(DEFAULT_ADMIN_ROLE) {
        _grantRole(AUTHORITY_ROLE, account);
        emit AuthorityGranted(account, msg.sender);
    }

    /// @notice Revoke AUTHORITY_ROLE from an account
    function revokeAuthority(address account) external onlyRole(DEFAULT_ADMIN_ROLE) {
        _revokeRole(AUTHORITY_ROLE, account);
        emit AuthorityRevoked(account, msg.sender);
    }

    /// @notice Check if an address is an authority
    function isAuthority(address account) external view returns (bool) {
        return hasRole(AUTHORITY_ROLE, account);
    }
}

