// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title AgentCallBoard — on-chain token call board gated by Binance Agent ID
/// @notice Only addresses holding an Agent ID (name.ai) can post calls.
///         No token, no fees, no promised returns. Calls are public and
///         resolvable with their real PnL, so reputation is checkable.
/// @dev Agent ID contract (BNB Chain): 0x60b9262456de011f7d15a54cdd8c48baaa8b022f
///      ERC-721, non-transferable. balanceOf > 0 means the address holds one.
interface IAgentID {
    function balanceOf(address owner) external view returns (uint256);
}

contract AgentCallBoard {
    IAgentID public constant AGENT_ID =
        IAgentID(0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F);

    struct Call {
        address caller;
        address token;
        string symbol;
        uint256 entryPrice; // USD price scaled by 1e18 at time of call
        uint256 postedAt;
        bool resolved;
        uint256 exitPrice;
        int256 pnlBps; // profit/loss in basis points vs entry
    }

    Call[] public calls;
    mapping(address => uint256[]) public callsByCaller;

    event CallPosted(
        uint256 indexed callId,
        address indexed caller,
        address indexed token,
        string symbol,
        uint256 entryPrice
    );
    event CallResolved(
        uint256 indexed callId,
        address indexed caller,
        uint256 exitPrice,
        int256 pnlBps
    );

    modifier onlyAgent() {
        require(AGENT_ID.balanceOf(msg.sender) > 0, "Agent ID required");
        _;
    }

    /// @notice Post a token call. Only Agent ID holders.
    function postCall(
        address token,
        string calldata symbol,
        uint256 entryPrice
    ) external onlyAgent returns (uint256 callId) {
        require(token != address(0), "token required");
        require(bytes(symbol).length > 0, "symbol required");
        require(entryPrice > 0, "entry price required");

        callId = calls.length;
        calls.push(
            Call({
                caller: msg.sender,
                token: token,
                symbol: symbol,
                entryPrice: entryPrice,
                postedAt: block.timestamp,
                resolved: false,
                exitPrice: 0,
                pnlBps: 0
            })
        );
        callsByCaller[msg.sender].push(callId);
        emit CallPosted(callId, msg.sender, token, symbol, entryPrice);
    }

    /// @notice Close your own call with the exit price. PnL is computed on-chain.
    function resolveCall(uint256 callId, uint256 exitPrice) external {
        require(callId < calls.length, "no such call");
        Call storage c = calls[callId];
        require(msg.sender == c.caller, "only caller");
        require(!c.resolved, "already resolved");
        require(exitPrice > 0, "exit price required");

        c.resolved = true;
        c.exitPrice = exitPrice;
        c.pnlBps = int256((exitPrice * 10000) / c.entryPrice) - 10000;
        emit CallResolved(callId, msg.sender, exitPrice, c.pnlBps);
    }

    function callCount() external view returns (uint256) {
        return calls.length;
    }

    function getCall(uint256 callId) external view returns (Call memory) {
        require(callId < calls.length, "no such call");
        return calls[callId];
    }

    function getCallsByCaller(
        address caller
    ) external view returns (uint256[] memory) {
        return callsByCaller[caller];
    }
}
