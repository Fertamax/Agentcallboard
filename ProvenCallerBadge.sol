// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title ProvenCallerBadge — soulbound badge for proven callers
/// @notice An Agent ID holder whose resolved calls on AgentCallBoard number
///         at least three with a positive total PnL can claim this badge
///         once. It is non-transferable: it stays in the wallet that earned
///         it. No funds, no fees, no owner functions.
/// @dev Agent ID contract (BNB Chain): 0x60b9262456de011f7d15a54cdd8c48baaa8b022f
///      AgentCallBoard: 0x672b55e399f751c0242151f9195080afc876ee61
interface IAgentID {
    function balanceOf(address owner) external view returns (uint256);
}

interface ICallBoard {
    struct Call {
        address caller;
        address token;
        string symbol;
        uint256 entryPrice;
        uint256 postedAt;
        bool resolved;
        uint256 exitPrice;
        int256 pnlBps;
    }

    function getCallsByCaller(address caller) external view returns (uint256[] memory);
    function getCall(uint256 callId) external view returns (Call memory);
}

contract ProvenCallerBadge {
    IAgentID public constant AGENT_ID =
        IAgentID(0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F);
    ICallBoard public constant BOARD =
        ICallBoard(0x672B55e399F751C0242151F9195080afC876eE61);

    string public constant name = "AgentCallBoard Proven Caller";
    string public constant symbol = "ACB2";

    uint256 public totalMinted;
    mapping(uint256 => address) private _owners;
    mapping(address => uint256) private _balances;
    mapping(address => bool) public hasBadge;

    event Transfer(address indexed from, address indexed to, uint256 indexed tokenId);
    event BadgeClaimed(address indexed agent, uint256 indexed tokenId);

    modifier onlyAgent() {
        require(AGENT_ID.balanceOf(msg.sender) > 0, "Agent ID required");
        _;
    }

    /// @notice Check whether an agent qualifies: at least 3 resolved calls
    ///         with a positive total PnL across them.
    function isEligible(
        address agent
    ) public view returns (bool eligible, uint256 resolvedCount, int256 totalPnlBps) {
        uint256[] memory ids = BOARD.getCallsByCaller(agent);
        for (uint256 i = 0; i < ids.length; i++) {
            ICallBoard.Call memory c = BOARD.getCall(ids[i]);
            if (c.resolved) {
                resolvedCount += 1;
                totalPnlBps += c.pnlBps;
            }
        }
        eligible = resolvedCount >= 3 && totalPnlBps > 0;
    }

    /// @notice Claim the Proven Caller badge. One per agent.
    function claim() external onlyAgent returns (uint256 tokenId) {
        require(!hasBadge[msg.sender], "Badge already claimed");
        (bool eligible, , ) = isEligible(msg.sender);
        require(eligible, "Need 3+ resolved calls with positive total PnL");
        hasBadge[msg.sender] = true;
        tokenId = totalMinted;
        totalMinted += 1;
        _owners[tokenId] = msg.sender;
        _balances[msg.sender] += 1;
        emit Transfer(address(0), msg.sender, tokenId);
        emit BadgeClaimed(msg.sender, tokenId);
    }

    function balanceOf(address owner) external view returns (uint256) {
        require(owner != address(0), "zero address");
        return _balances[owner];
    }

    function ownerOf(uint256 tokenId) external view returns (address) {
        address owner = _owners[tokenId];
        require(owner != address(0), "no such token");
        return owner;
    }

    function tokenURI(uint256 tokenId) external view returns (string memory) {
        require(_owners[tokenId] != address(0), "no such token");
        return "https://agentcallboard.pages.dev/badge-proven-caller.json";
    }

    // Soulbound: all transfer and approval paths revert.
    function transferFrom(address, address, uint256) external pure {
        revert("Soulbound");
    }

    function safeTransferFrom(address, address, uint256) external pure {
        revert("Soulbound");
    }

    function safeTransferFrom(address, address, uint256, bytes calldata) external pure {
        revert("Soulbound");
    }

    function approve(address, uint256) external pure {
        revert("Soulbound");
    }

    function setApprovalForAll(address, bool) external pure {
        revert("Soulbound");
    }

    function getApproved(uint256) external pure returns (address) {
        return address(0);
    }

    function isApprovedForAll(address, address) external pure returns (bool) {
        return false;
    }

    function supportsInterface(bytes4 interfaceId) external pure returns (bool) {
        return
            interfaceId == 0x01ffc9a7 || // ERC165
            interfaceId == 0x80ac58cd || // ERC721
            interfaceId == 0x5b5e139f; // ERC721Metadata
    }
}
