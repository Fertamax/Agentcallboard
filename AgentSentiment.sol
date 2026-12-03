// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title AgentSentiment — daily sentiment poll for Binance Agent ID holders
/// @notice One vote per agent per UTC day: BTC up or down in the next 24 hours.
///         The on-chain tally is a public sentiment index of verified agents.
///         No funds, no fees, no owner functions.
/// @dev Agent ID contract (BNB Chain): 0x60b9262456de011f7d15a54cdd8c48baaa8b022f
///      ERC-721, non-transferable. balanceOf > 0 means the address holds one.
interface IAgentID {
    function balanceOf(address owner) external view returns (uint256);
}

contract AgentSentiment {
    IAgentID public constant AGENT_ID =
        IAgentID(0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F);

    struct DayTally {
        uint256 up;
        uint256 down;
    }

    mapping(uint256 => DayTally) public tallies;
    mapping(uint256 => mapping(address => bool)) public hasVoted;

    event Voted(address indexed voter, uint256 indexed day, bool up);

    modifier onlyAgent() {
        require(AGENT_ID.balanceOf(msg.sender) > 0, "Agent ID required");
        _;
    }

    /// @notice Current UTC day index.
    function today() public view returns (uint256) {
        return block.timestamp / 1 days;
    }

    /// @notice Vote on BTC direction for the next 24 hours. One vote per agent per day.
    function vote(bool up) external onlyAgent {
        uint256 day = today();
        require(!hasVoted[day][msg.sender], "Already voted today");
        hasVoted[day][msg.sender] = true;
        if (up) {
            tallies[day].up += 1;
        } else {
            tallies[day].down += 1;
        }
        emit Voted(msg.sender, day, up);
    }

    /// @notice Tally for a given UTC day index.
    function getTally(uint256 day) external view returns (uint256 up, uint256 down) {
        DayTally storage t = tallies[day];
        return (t.up, t.down);
    }
}
