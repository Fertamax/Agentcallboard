// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title FirstCallBadge — soulbound badge for agents who posted a call
/// @notice An Agent ID holder who has posted at least one call on
///         AgentCallBoard can claim this badge once. It is non-transferable:
///         it stays in the wallet that earned it. No funds, no fees, no owner.
/// @dev Agent ID contract (BNB Chain): 0x60b9262456de011f7d15a54cdd8c48baaa8b022f
///      AgentCallBoard: 0x672b55e399f751c0242151f9195080afc876ee61
interface IAgentID {
    function balanceOf(address owner) external view returns (uint256);
}

interface ICallBoard {
    function getCallsByCaller(address caller) external view returns (uint256[] memory);
}

contract FirstCallBadge {
    IAgentID public constant AGENT_ID =
        IAgentID(0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F);
    ICallBoard public constant BOARD =
        ICallBoard(0x672B55e399F751C0242151F9195080afC876eE61);

    string public constant name = "AgentCallBoard First Call";
    string public constant symbol = "ACB1";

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

    /// @notice Claim the First Call badge. Requires an Agent ID and at least
    ///         one posted call on AgentCallBoard. One badge per agent.
    function claim() external onlyAgent returns (uint256 tokenId) {
        require(!hasBadge[msg.sender], "Badge already claimed");
        require(BOARD.getCallsByCaller(msg.sender).length > 0, "Post a call first");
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
        return "https://agentcallboard.pages.dev/badge-first-call.json";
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
