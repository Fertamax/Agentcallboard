// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title AgentDuels — head-to-head market duels between Agent ID holders
/// @notice One agent opens a challenge on BTC or ETH direction over a fixed
///         duration. Another agent takes the opposite side. Entry and exit
///         prices come from Chainlink feeds on BNB Smart Chain, so neither
///         side can manipulate the result. The stake is reputation: Agent ID
///         is one-per-person and non-transferable, so a duel record cannot
///         be bought, sold, or reset. No funds, no fees, no owner functions.
/// @dev Agent ID contract (BNB Chain): 0x60b9262456de011f7d15a54cdd8c48baaa8b022f
///      Chainlink BTC/USD: 0x264990fbd0A4796A3E3d8E37C4d5F87a3aCa5Ebf (8 decimals)
///      Chainlink ETH/USD: 0x9ef1B8c0E4F7dc8bF5719Ea496883DC6401d5b2e (8 decimals)
interface IAgentID {
    function balanceOf(address owner) external view returns (uint256);
}

interface IPriceFeed {
    function latestRoundData()
        external
        view
        returns (
            uint80 roundId,
            int256 answer,
            uint256 startedAt,
            uint256 updatedAt,
            uint80 answeredInRound
        );
}

contract AgentDuels {
    IAgentID public constant AGENT_ID =
        IAgentID(0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F);
    IPriceFeed public constant BTC_FEED =
        IPriceFeed(0x264990fbd0A4796A3E3d8E37C4d5F87a3aCa5Ebf);
    IPriceFeed public constant ETH_FEED =
        IPriceFeed(0x9ef1B8c0E4F7dc8bF5719Ea496883DC6401d5b2e);

    uint256 public constant MAX_STALENESS = 3600; // seconds

    struct Duel {
        address opener;
        address accepter;
        uint8 asset; // 0 = BTC, 1 = ETH
        bool openerUp; // opener's direction; accepter takes the opposite
        int256 entryPrice; // Chainlink answer, 8 decimals
        int256 exitPrice;
        uint256 openedAt;
        uint256 expiresAt;
        bool settled;
        bool cancelled;
        address winner; // address(0) until settled; stays 0 on draw
    }

    struct Record {
        uint256 wins;
        uint256 losses;
        uint256 draws;
    }

    Duel[] public duels;
    mapping(address => Record) public records;

    event DuelOpened(
        uint256 indexed duelId,
        address indexed opener,
        uint8 asset,
        bool openerUp,
        int256 entryPrice,
        uint256 expiresAt
    );
    event DuelAccepted(uint256 indexed duelId, address indexed accepter);
    event DuelSettled(
        uint256 indexed duelId,
        address indexed winner,
        int256 exitPrice
    );
    event DuelCancelled(uint256 indexed duelId);

    modifier onlyAgent() {
        require(AGENT_ID.balanceOf(msg.sender) > 0, "Agent ID required");
        _;
    }

    function _feed(uint8 asset) internal pure returns (IPriceFeed) {
        if (asset == 0) return BTC_FEED;
        if (asset == 1) return ETH_FEED;
        revert("asset must be 0 (BTC) or 1 (ETH)");
    }

    function _price(uint8 asset) internal view returns (int256) {
        (, int256 answer, , uint256 updatedAt, ) = _feed(asset).latestRoundData();
        require(answer > 0, "bad price");
        require(updatedAt > 0 && block.timestamp - updatedAt <= MAX_STALENESS, "stale price");
        return answer;
    }

    /// @notice Open a duel. Asset 0 = BTC, 1 = ETH. Duration 1 to 72 hours.
    function openDuel(
        uint8 asset,
        bool up,
        uint32 durationHours
    ) external onlyAgent returns (uint256 duelId) {
        require(durationHours >= 1 && durationHours <= 72, "duration 1-72h");
        int256 entry = _price(asset);
        duelId = duels.length;
        uint256 expires = block.timestamp + uint256(durationHours) * 1 hours;
        duels.push(
            Duel({
                opener: msg.sender,
                accepter: address(0),
                asset: asset,
                openerUp: up,
                entryPrice: entry,
                exitPrice: 0,
                openedAt: block.timestamp,
                expiresAt: expires,
                settled: false,
                cancelled: false,
                winner: address(0)
            })
        );
        emit DuelOpened(duelId, msg.sender, asset, up, entry, expires);
    }

    /// @notice Accept an open duel, taking the opposite direction.
    function acceptDuel(uint256 duelId) external onlyAgent {
        require(duelId < duels.length, "no such duel");
        Duel storage d = duels[duelId];
        require(!d.cancelled && !d.settled, "duel closed");
        require(d.accepter == address(0), "already accepted");
        require(msg.sender != d.opener, "cannot accept own duel");
        require(block.timestamp < d.expiresAt, "duel expired");
        d.accepter = msg.sender;
        emit DuelAccepted(duelId, msg.sender);
    }

    /// @notice Withdraw an unaccepted duel. Opener only.
    function cancelDuel(uint256 duelId) external {
        require(duelId < duels.length, "no such duel");
        Duel storage d = duels[duelId];
        require(msg.sender == d.opener, "only opener");
        require(d.accepter == address(0), "already accepted");
        require(!d.cancelled && !d.settled, "duel closed");
        d.cancelled = true;
        emit DuelCancelled(duelId);
    }

    /// @notice Settle an accepted duel after expiry. Anyone can call.
    function settleDuel(uint256 duelId) external {
        require(duelId < duels.length, "no such duel");
        Duel storage d = duels[duelId];
        require(!d.cancelled && !d.settled, "duel closed");
        require(d.accepter != address(0), "not accepted");
        require(block.timestamp >= d.expiresAt, "not expired yet");
        int256 exit = _price(d.asset);
        d.exitPrice = exit;
        d.settled = true;
        if (exit == d.entryPrice) {
            records[d.opener].draws += 1;
            records[d.accepter].draws += 1;
        } else {
            bool upWon = exit > d.entryPrice;
            address winner = (upWon == d.openerUp) ? d.opener : d.accepter;
            address loser = (winner == d.opener) ? d.accepter : d.opener;
            d.winner = winner;
            records[winner].wins += 1;
            records[loser].losses += 1;
        }
        emit DuelSettled(duelId, d.winner, exit);
    }

    function duelCount() external view returns (uint256) {
        return duels.length;
    }

    function getDuel(uint256 duelId) external view returns (Duel memory) {
        require(duelId < duels.length, "no such duel");
        return duels[duelId];
    }

    function getRecord(
        address agent
    ) external view returns (uint256 wins, uint256 losses, uint256 draws) {
        Record storage r = records[agent];
        return (r.wins, r.losses, r.draws);
    }
}
