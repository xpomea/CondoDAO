import { ethers } from "ethers";

async function main() {
  const RPC_URL = "https://eth-sepolia.g.alchemy.com/v2/zGIqFv9a203HFk3KGWaPS";
  const provider = new ethers.JsonRpcProvider(RPC_URL);

  const abi = [
    "function governanceToken() view returns (address)",
    "function proposals(uint256) view returns (address contractor, uint256 amount, string description, uint256 snapshotBlock, uint256 deadline, uint256 votesFor, bool executed)",
    "function hasVoted(uint256 proposalId, address voter) view returns (bool)"
  ];

  const contractAddress = "0xf2c8C87565E38298f112F4d769a78262Ea906413"; 
  const dao = new ethers.Contract(contractAddress, abi, provider);

  const CHECK_VOTER_ADDRESS = "0x328809Bc894f92807417D2dAD6b7C998c1aFdac6";
  const CHECK_PROPOSAL_INDEX = 0;

  console.log(`Reading status of DAO: ${contractAddress}`);
  console.log("==================================================");

  try {
    const tokenAddr = await dao.governanceToken();
    console.log(`🔗 Vote token: ${tokenAddr}\n`);

    // --- Proposals list ---
    console.log("📋 LIST OF ALL PROPOSALS:");
    let i = 0;
    let endReached = false;

    while (!endReached) {
      try {
        const p = await dao.proposals(i);
        
        console.log(`\n--- Proposal #${i} ---`);
        console.log(`📝 Description: ${p.description}`);
        console.log(`👷 Contractor: ${p.contractor}`);
        console.log(`💰 Amount: ${ethers.formatEther(p.amount)} ETH`);
        console.log(`🗳️ VotesFor: ${ethers.formatEther(p.votesFor)} CVT`);
        console.log(`📅 Deadline: ${new Date(Number(p.deadline) * 1000).toLocaleString()}`);
        console.log(`✅ Executed: ${p.executed ? "Да" : "Нет"}`);
        
        i++;
      } catch (e) {
        endReached = true;
        if (i === 0) console.log("No proposals yet.");
      }
    }

    // --- Check if voter has voted ---
    console.log("\n==================================================");
    console.log(`🔍 VOTING STATUS:`);
    
    const voted = await dao.hasVoted(CHECK_PROPOSAL_INDEX, CHECK_VOTER_ADDRESS);
    
    console.log(`Proposal ID: ${CHECK_PROPOSAL_INDEX}`);
    console.log(`Voter: ${CHECK_VOTER_ADDRESS}`);
    console.log(`Status: ${voted ? "VOTED ✅" : "NOT VOTED ❌"}`);

  } catch (error) {
    console.error("❌ Critical error:", error.message);
  }
}

main();