// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./CondoToken.sol";

contract CondoDAO {
    CondoToken public governanceToken;

    struct Proposal {
        address payable contractor;
        uint256 amount;
        string description;
        uint256 snapshotBlock;
        uint256 deadline;
        uint256 votesFor;
        bool executed;
    }

    Proposal[] public proposals;
    mapping(uint256 => mapping(address => bool)) public hasVoted;

    error InsufficientBalance();
    error QuorumNotReached();
    error AlreadyVoted();
    error ZeroVotingWeight();
    error VotingEnded();
    error VotingActive();
    error TransferFailed();
    error ProposalAlreadyExecuted();

    constructor(address _governanceToken) {
        governanceToken = CondoToken(_governanceToken);
    }

    receive() external payable {}

    function createProposal(address payable _contractor, uint256 _amount, string memory _description)
        external
        returns (uint256)
    {
        uint256 proposalId = proposals.length;

        proposals.push(
            Proposal({
                contractor: _contractor,
                amount: _amount,
                description: _description,
                snapshotBlock: block.number - 1,
                deadline: block.timestamp + 1 weeks,
                votesFor: 0,
                executed: false
            })
        );

        return proposalId;
    }

    function vote(uint256 _proposalId) external {
        Proposal storage proposal = proposals[_proposalId];

        if (block.timestamp >= proposal.deadline) revert VotingEnded();
        if (hasVoted[_proposalId][msg.sender]) revert AlreadyVoted();

        uint256 weight = governanceToken.getPastVotes(msg.sender, proposal.snapshotBlock);

        if (weight == 0) revert ZeroVotingWeight();

        proposal.votesFor += weight;
        hasVoted[_proposalId][msg.sender] = true;
    }

    function executeProposal(uint256 _proposalId) external {
        Proposal storage proposal = proposals[_proposalId];

        if (block.timestamp < proposal.deadline) revert VotingActive();
        if (proposal.executed) revert ProposalAlreadyExecuted();
        if (address(this).balance < proposal.amount) revert InsufficientBalance();

        uint256 pastTotalSupply = governanceToken.getPastTotalSupply(proposal.snapshotBlock);

        if (proposal.votesFor * 2 <= pastTotalSupply) revert QuorumNotReached();

        proposal.executed = true;

        (bool success,) = proposal.contractor.call{value: proposal.amount}("");
        if (!success) revert TransferFailed();
    }
}
