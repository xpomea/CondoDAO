// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test, console} from "forge-std/Test.sol";
import {CondoToken} from "../src/CondoToken.sol";
import {CondoDAO} from "../src/CondoDAO.sol";

contract CondoDAOTest is Test {
    CondoToken public token;
    CondoDAO public dao;

    // Создаем тестовые аккаунты
    address public admin = makeAddr("admin");
    address public alice = makeAddr("alice");
    address public bob = makeAddr("bob");
    address public charlie = makeAddr("charlie");
    address payable public contractor = payable(makeAddr("contractor"));

    function setUp() public {
        vm.startPrank(admin);
        
        // 1. Деплоим контракты
        token = new CondoToken();
        dao = new CondoDAO(address(token));

        // 2. Распределяем токены (всего 1000)
        // Дадим Alice 400 (40%), а Bob 600 (60%)
        uint256 decimals = 10 ** token.decimals();
        token.transfer(alice, 400 * decimals);
        token.transfer(bob, 600 * decimals);
        vm.stopPrank();

        // 3. АКТИВАЦИЯ ГОЛОСА (Делегирование)
        vm.prank(alice);
        token.delegate(alice);
        
        vm.prank(bob);
        token.delegate(bob);
        // Charlie токены не получает и не делегирует

        // 4. Проматываем 1 блок вперед, чтобы чекпоинты остались в прошлом
        vm.roll(block.number + 1);

        // 5. Закидываем на баланс DAO немного тестового эфира для оплаты ремонта
        vm.deal(address(dao), 10 ether);
    }

    /* --- ТЕСТЫ ДЛЯ createProposal --- */
    function test_CreateProposal() public {
        uint256 amount = 5 ether;
        string memory desc = "Fix the roof";
        
        uint256 proposalId = dao.createProposal(contractor, amount, desc);
        
        // ID первой пропозиции должен быть 0
        assertEq(proposalId, 0);
        
        // Читаем данные из контракта
        (address _contractor, uint256 _amount, , uint256 _snapshotBlock, uint256 _deadline, , ) = dao.proposals(proposalId);
        
        assertEq(_contractor, contractor);
        assertEq(_amount, amount);
        assertEq(_snapshotBlock, block.number);
        assertEq(_deadline, block.timestamp + 1 weeks);
    }

    /* --- ТЕСТЫ ДЛЯ vote --- */
    function test_Vote_Success() public {
        uint256 pid = dao.createProposal(contractor, 5 ether, "Fix roof");
        vm.roll(block.number + 1);
        
        vm.prank(alice);
        dao.vote(pid);
        
        (, , , , , uint256 votesFor, ) = dao.proposals(pid);
        // Проверяем, что голоса Алисы учтены
        assertEq(votesFor, 400 * 10 ** token.decimals());
        assertTrue(dao.hasVoted(pid, alice));
    }

    function test_RevertIf_AlreadyVoted() public {
        uint256 pid = dao.createProposal(contractor, 5 ether, "Fix roof");
        vm.roll(block.number + 1);
        
        vm.startPrank(alice);
        dao.vote(pid); // Первый голос проходит
        
        vm.expectRevert(CondoDAO.AlreadyVoted.selector);
        dao.vote(pid); // Второй должен упасть
        vm.stopPrank();
    }

    function test_RevertIf_ZeroVotingWeight() public {
        uint256 pid = dao.createProposal(contractor, 5 ether, "Fix roof");
        vm.roll(block.number + 1);
        
        // У Charlie нет токенов
        vm.prank(charlie);
        vm.expectRevert(CondoDAO.ZeroVotingWeight.selector);
        dao.vote(pid);
    }

    function test_RevertIf_VotingEnded() public {
        uint256 pid = dao.createProposal(contractor, 5 ether, "Fix roof");
        vm.roll(block.number + 1);
        
        // Машина времени: прыгаем ровно на дедлайн
        vm.warp(block.timestamp + 1 weeks);
        
        vm.prank(alice);
        vm.expectRevert(CondoDAO.VotingEnded.selector);
        dao.vote(pid);
    }

    function test_RevertIf_DoubleVotingViaTransfer() public {
        uint256 pid = dao.createProposal(contractor, 5 ether, "Fix roof");
        vm.roll(block.number + 1);
        
        // 2. Алиса честно голосует своим весом (400)
        vm.prank(alice);
        dao.vote(pid);

        // 3. Имитируем майнинг нового блока.
        vm.roll(block.number + 1);
        
        // 4. Злонамеренный перевод: Алиса передает все свои токены Чарли
        vm.startPrank(alice);
        token.transfer(charlie, 400 * 10 ** token.decimals());
        vm.stopPrank();
        
        // 5. Чарли получает токены и активирует свой вес голоса
        vm.prank(charlie);
        token.delegate(charlie);
        
        // 6. Чарли пытается проголосовать за ту же пропозицию.
        // Хотя сейчас у него 400 токенов, контракт проверяет его баланс 
        // на момент snapshotBlock, где у него было 0.
        vm.prank(charlie);
        vm.expectRevert(CondoDAO.ZeroVotingWeight.selector);
        dao.vote(pid);

        // 7. Объективно проверяем, что количество голосов "ЗА" не увеличилось
        // и осталось равно изначальным 400 голосам Алисы.
        (, , , , , uint256 votesFor, ) = dao.proposals(pid);
        assertEq(votesFor, 400 * 10 ** token.decimals());
    }

    /* --- ТЕСТЫ ДЛЯ executeProposal --- */
    function test_ExecuteProposal_Success() public {
        uint256 pid = dao.createProposal(contractor, 5 ether, "Fix roof");
        vm.roll(block.number + 1);
        
        // Голосует Bob (у него 60%, этого достаточно для кворума > 50%)
        vm.prank(bob);
        dao.vote(pid);
        
        // Машина времени: прыгаем на дедлайн + 1 секунда
        vm.warp(block.timestamp + 1 weeks + 1);
        
        uint256 contractorBalanceBefore = contractor.balance;
        
        dao.executeProposal(pid);
        
        (, , , , , , bool executed) = dao.proposals(pid);
        assertTrue(executed);
        // Проверяем, что подрядчик получил свои ETH
        assertEq(contractor.balance, contractorBalanceBefore + 5 ether);
    }

    function test_RevertIf_VotingActive() public {
        uint256 pid = dao.createProposal(contractor, 5 ether, "Fix roof");
        vm.roll(block.number + 1);
        
        vm.prank(bob);
        dao.vote(pid);
        
        // Пытаемся выполнить до истечения дедлайна
        vm.expectRevert(CondoDAO.VotingActive.selector);
        dao.executeProposal(pid);
    }

    function test_RevertIf_QuorumNotReached() public {
        uint256 pid = dao.createProposal(contractor, 5 ether, "Fix roof");
        vm.roll(block.number + 1);
        
        // Голосует только Alice (40% < 50%)
        vm.prank(alice);
        dao.vote(pid);
        
        vm.warp(block.timestamp + 1 weeks + 1);
        
        vm.expectRevert(CondoDAO.QuorumNotReached.selector);
        dao.executeProposal(pid);
    }

    /* --- FUZZ ТЕСТЫ --- */

    // 1. Фаззинг времени: проверяем, что голос строго блокируется после дедлайна
    // Foundry будет подставлять случайные значения в jumpTime при каждом прогоне
    function testFuzz_Vote_RevertIf_VotingEnded(uint256 jumpTime) public {
        uint256 pid = dao.createProposal(contractor, 5 ether, "Fix roof");
        vm.roll(block.number + 1);

        // Ограничиваем случайное время: от ровно 1 недели до 100 лет (чтобы точно перешагнуть дедлайн)
        // bound() — встроенная функция Foundry для сужения диапазона случайных чисел
        jumpTime = bound(jumpTime, 1 weeks, 100 * 365 days);

        // Машина времени: прыгаем на случайное значение ПОСЛЕ дедлайна
        vm.warp(block.timestamp + jumpTime);

        vm.prank(alice);
        vm.expectRevert(CondoDAO.VotingEnded.selector);
        dao.vote(pid);
    }

    // 2. Фаззинг математики кворума: проверяем строгость порога в 50%
    function testFuzz_ExecuteProposal_Quorum(uint256 votesForAlice) public {
        // У нас жестко задан supply в 1000 токенов (1000 * 10^18).
        // Фаззер будет случайно выбирать, сколько из них достанется Алисе.
        uint256 maxTokens = 1000 * 10 ** token.decimals();
        votesForAlice = bound(votesForAlice, 0, maxTokens);
        
        uint256 votesForBob = maxTokens - votesForAlice;

        // Разворачиваем новые контракты прямо внутри теста, чтобы 
        // переопределить распределение балансов из функции setUp()
        CondoToken fuzzToken = new CondoToken();
        CondoDAO fuzzDao = new CondoDAO(address(fuzzToken));
        vm.deal(address(fuzzDao), 10 ether);

        // Распределяем случайные доли
        fuzzToken.transfer(alice, votesForAlice);
        fuzzToken.transfer(bob, votesForBob);

        // Активируем вес голоса
        vm.prank(alice);
        fuzzToken.delegate(alice);
        vm.prank(bob);
        fuzzToken.delegate(bob);

        // Запускаем голосование
        uint256 pid = fuzzDao.createProposal(contractor, 5 ether, "Fix roof");
        vm.roll(block.number + 1);

        // Голосует только Алиса своим случайным весом
        if (votesForAlice > 0) {
            vm.prank(alice);
            fuzzDao.vote(pid);
        }

        // Прыгаем за дедлайн, чтобы открыть возможность вызова executeProposal
        vm.warp(block.timestamp + 1 weeks + 1);

        // Инвариант: пропозиция должна пройти ТОЛЬКО если голосов строго больше 50%
        if (votesForAlice * 2 > maxTokens) {
            fuzzDao.executeProposal(pid);
            (, , , , , , bool executed) = fuzzDao.proposals(pid);
            assertTrue(executed);
        } else {
            // Если голосов <= 50%, ожидаем математический revert
            vm.expectRevert(CondoDAO.QuorumNotReached.selector);
            fuzzDao.executeProposal(pid);
        }
    }
}