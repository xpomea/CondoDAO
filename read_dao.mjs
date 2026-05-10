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

  console.log(`Підключено до контракту CondoDAO за адресою: ${contractAddress}`);
  console.log("--------------------------------------------------");

  try {
    // Token address
    const tokenAddress = await dao.governanceToken();
    console.log(`🔗 Адреса токена CondoToken: ${tokenAddress}`);

    // Proposal 0
    console.log("⏳ Читаємо пропозицію №0...");
    const proposal = await dao.proposals(0);

    console.log(`\n📄 Дані пропозиції №0:`);
    console.log(`Підрядник (Contractor): ${proposal.contractor}`);
    console.log(`Сума (Amount): ${ethers.formatEther(proposal.amount)} ETH`);
    console.log(`Опис (Description): ${proposal.description}`);
    console.log(`Блок фіксації (Snapshot Block): ${proposal.snapshotBlock.toString()}`);
    const deadlineDate = new Date(Number(proposal.deadline) * 1000);
    console.log(`Дедлайн (Deadline): ${deadlineDate.toLocaleString()}`);
    console.log(`Голосів "ЗА" (Votes For): ${ethers.formatEther(proposal.votesFor)} CVT`);
    console.log(`Виконано (Executed): ${proposal.executed}`);

    // One voter
    const testAddress = "0x0000000000000000000000000000000000000000";
    const voted = await dao.hasVoted(0, testAddress);
    console.log(`\nЧи голосувала адреса ${testAddress}? ${voted ? "Так" : "Ні"}`);

  } catch (error) {
    console.error("\n❌ Помилка читання. Можливо, контракт ще не задеплоєний за цією адресою, або масив proposals порожній (немає пропозиції з ID 0).");
    console.error(error.shortMessage || error.message);
  }
}

main();