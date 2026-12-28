// SPDX-License-Identifier: MIT
pragma solidity ^0.8.6;

import "./System.sol";
import "./utils/ArrayUtil.sol";
import "./utils/RewardUtil.sol";

contract SuperNodeLogic is ISuperNodeLogic, System {
    event SNRegister(address _addr, address _operator, uint _amount, uint _lockDay, uint _reocrdID);
    event SNAppendRegister(address _addr, address _operator, uint _amount, uint _lockDay, uint _recordID);
    event SNAddressChanged(address _addr, address _newAddr);
    event SNEnodeChanged(address _addr, string _newEnode, string _oldEnode);
    event SNStateUpdate(address _addr, uint _newState, uint _oldState);
    event SystemReward(address _nodeAddr, uint _nodeType, address[] _addrs, uint[] _rewardTypes, uint[] _amounts);
    event SNDissolve(address _addr, uint _id, address _creator, uint _lockID);
    event SNRemoveMember(address _addr, uint _id, address _founder, uint _lockID);
    event SNQuitMember(address _addr, uint _id, address _founder, uint _lockID);

    function register(bool _isUnion, address _addr, uint _lockDay, string memory _name, string memory _enode, string memory _description, uint _creatorIncentive, uint _partnerIncentive, uint _voterIncentive) public payable override {
        require(_addr != address(0), "invalid address");
        require(_addr != msg.sender, "address can't be caller");
        require(!getSuperNodeStorage().existNodeAddress(_addr), "existent address");
        // require(!getSuperNodeStorage().existNodeFounder(_addr), "address can't be founder of supernode and masternode");
        require(!getSuperNodeStorage().existNodeAddress(msg.sender), "caller can't be supernode and masternode");
        if(!_isUnion) {
            require(msg.value >= getPropertyValue("supernode_min_amount") * Constant.COIN, "less than min lock amount");
        } else {
            require(msg.value >= getPropertyValue("supernode_union_min_amount") * Constant.COIN, "less than min union lock amount");
        }
        require(_lockDay >= getPropertyValue("supernode_min_lockday"), "less than min lock day");
        require(bytes(_name).length >= Constant.MIN_SN_NAME_LEN && bytes(_name).length <= Constant.MAX_SN_NAME_LEN, "invalid name");
        require(!getSuperNodeStorage().existName(_name), "existent name");
        string memory enode = compressEnode(_enode);
        require(bytes(enode).length >= Constant.MIN_NODE_ENODE_LEN && bytes(enode).length <= Constant.MAX_NODE_ENODE_LEN, "invalid enode");
        require(!getSuperNodeStorage().existNodeEnode(enode), "existent enode");
        require(bytes(_description).length >= Constant.MIN_NODE_DESCRIPTION_LEN && bytes(_description).length <= Constant.MAX_NODE_DESCRIPTION_LEN, "invalid description");
        require(_creatorIncentive + _partnerIncentive + _voterIncentive == Constant.MAX_INCENTIVE, "invalid incentive");
        require(_creatorIncentive >= Constant.MIN_SN_CREATOR_INCENTIVE && _creatorIncentive <= Constant.MAX_SN_CREATOR_INCENTIVE, "creator incentive exceed 10%");
        require(_partnerIncentive >= Constant.MIN_SN_PARTNER_INCENTIVE && _partnerIncentive <= Constant.MAX_SN_PARTNER_INCENTIVE, "partner incentive is 40% - 50%");
        require(_voterIncentive >= Constant.MIN_SN_VOTER_INCENTIVE && _voterIncentive <= Constant.MAX_SN_VOTER_INCENTIVE, "creator incentive is 40% - 50%");
        uint lockID = getAccountManager().deposit{value: msg.value}(msg.sender, _lockDay);
        uint unlockHeight = block.number + _lockDay * Constant.SECONDS_IN_DAY / getPropertyValue("block_space");
        ISuperNodeStorage.IncentivePlan memory incentive = ISuperNodeStorage.IncentivePlan(_creatorIncentive, _partnerIncentive, _voterIncentive);
        getSuperNodeStorage().create(_addr, _isUnion, lockID, msg.value, _name, enode, _description, incentive, unlockHeight);
        getAccountManager().setRecordFreezeInfo(lockID, _addr, _lockDay); // creator's lock id can't register other supernode again
        emit SNRegister(_addr, msg.sender, msg.value, _lockDay, lockID);
    }

    function appendRegister(address _addr, uint _lockDay) public payable override {
        ISuperNodeStorage snStorage = getSuperNodeStorage();
        uint id = snStorage.addr2id(_addr);
        require(id != 0, "non-existent supernode");
        require(!snStorage.existNodeAddress(msg.sender), "caller can't be supernode and masternode");
        require(snStorage.isUnion(_addr), "can't append-register independent supernode");
        require(msg.value >= getPropertyValue("supernode_append_min_amount") * Constant.COIN, "less than min append lock amount");
        require(_lockDay >= getPropertyValue("supernode_append_min_lockday"), "less than min append lock day");
        IAccountManager accountManager = getAccountManager();
        uint lockID = accountManager.deposit{value: msg.value}(msg.sender, _lockDay);
        uint unlockHeight = block.number + _lockDay * Constant.SECONDS_IN_DAY / getPropertyValue("block_space");
        snStorage.append(id, lockID, msg.value, unlockHeight);
        accountManager.setRecordFreezeInfo(lockID, _addr, getPropertyValue("record_supernode_freezeday")); // partner's lock id can't register other supernode until unfreeze it
        emit SNAppendRegister(_addr, msg.sender, msg.value, _lockDay, lockID);
    }

    function turnRegister(address _addr, uint _lockID) public override {
        ISuperNodeStorage snStorage = getSuperNodeStorage();
        uint id = snStorage.addr2id(_addr);
        require(id != 0, "non-existent supernode");
        require(!snStorage.existNodeAddress(msg.sender), "caller can't be supernode and masternode");
        require(snStorage.isUnion(_addr), "can't turn-register independent supernode");
        IAccountManager accountManager = getAccountManager();
        IAccountManager.AccountRecord memory record = accountManager.getRecordByID(_lockID);
        require(record.addr == msg.sender, "you aren't record owner");
        require(block.number < record.unlockHeight, "record isn't locked");
        require(record.amount >= getPropertyValue("supernode_append_min_amount") * Constant.COIN, "less than min append lock amount");
        require(record.lockDay >= getPropertyValue("supernode_append_min_lockday"), "less than min append lock day");
        IAccountManager.RecordUseInfo memory useinfo = accountManager.getRecordUseInfo(_lockID);
        require(block.number >= useinfo.unfreezeHeight && block.number >= useinfo.releaseHeight, "record is freezen");
        if(useinfo.votedAddr != address(0)) {
            getSNVote().removeVoteOrApproval2(msg.sender, _lockID);
        }
        if(isSN(useinfo.frozenAddr)) {
            getSuperNodeLogic().removeMember(useinfo.frozenAddr, _lockID);
        } else if(isMN(useinfo.frozenAddr)) {
            getMasterNodeLogic().removeMember(useinfo.frozenAddr, _lockID);
        }
        snStorage.append(id, _lockID, record.amount, record.unlockHeight);
        accountManager.setRecordFreezeInfo(_lockID, _addr, getPropertyValue("record_supernode_freezeday")); // partner's lock id can't register other supernode until unfreeze it
        emit SNAppendRegister(_addr, msg.sender, record.amount, record.lockDay, _lockID);
    }

    function quit(uint256 _id) public override {
        ISuperNodeStorage snStorage = getSuperNodeStorage();
        address addr = snStorage.id2addr(_id);
        require(addr != address(0), "non-existent supernode");
        uint256 lockID;
        IAccountManager accountManager = getAccountManager();
        IAccountManager.RecordUseInfo memory useinfo;
        ISuperNodeStorage.MemberInfo[] memory founders = snStorage.getFounders(_id);
        uint len = founders.length;
        for(uint256 i = 1; i < len; i++) { // creator(founders[0]) can't quit
            if(founders[i].addr != msg.sender) {
                continue;
            }
            lockID = founders[i].lockID;
            useinfo = accountManager.getRecordUseInfo(lockID);
            // if(block.number < useinfo.unfreezeHeight) {
            //     continue;
            // }
            snStorage.removeMember(_id, i);
            accountManager.setRecordFreezeInfo(lockID, addr, 0);
            emit SNQuitMember(addr, _id, msg.sender, lockID);
        }
    }

    function remove(uint256 _id, address _partner) public override {
        ISuperNodeStorage snStorage = getSuperNodeStorage();
        address addr = snStorage.id2addr(_id);
        require(addr != address(0), "non-existent supernode");
        require(snStorage.id2creator(_id) == msg.sender, "invalid caller");
        uint256 lockID;
        IAccountManager accountManager = getAccountManager();
        IAccountManager.RecordUseInfo memory useinfo;
        ISuperNodeStorage.MemberInfo[] memory founders = snStorage.getFounders(_id);
        uint len = founders.length;
        for(uint256 i = 1; i < len; i++) {
            if(founders[i].addr != _partner) {
                continue;
            }
            lockID = founders[i].lockID;
            useinfo = accountManager.getRecordUseInfo(lockID);
            // if(block.number < useinfo.unfreezeHeight) {
            //     continue;
            // }
            snStorage.removeMember(_id, i);
            accountManager.setRecordFreezeInfo(lockID, addr, 0);
            emit SNRemoveMember(addr, _id, _partner, lockID);
        }
    }

    function reward(address _addr) public payable override onlySystemRewardContract {
        require(msg.value >= RewardUtil.getSNReward(block.number, getPropertyValue("block_space")), "invalid supernode reward");
        ISuperNodeStorage snStorage = getSuperNodeStorage();
        address[] memory sns = snStorage.getTops();
        bool flag = false;
        for(uint i; i < sns.length; i++) {
            if(_addr == sns[i]) {
                flag = true;
                break;
            }
        }
        require(flag, "addr isn't top49");
        uint id = snStorage.addr2id(_addr);
        address creator = snStorage.id2creator(id);
        ISuperNodeStorage.IncentivePlan memory incentivePlan = snStorage.getIncentivePlan(id);
        uint creatorReward = msg.value * incentivePlan.creator / Constant.MAX_INCENTIVE;
        uint partnerReward = msg.value * incentivePlan.partner / Constant.MAX_INCENTIVE;
        uint voterReward = msg.value - creatorReward - partnerReward;
        rewardCreator(_addr, creator, creatorReward);
        rewardFounders(_addr, snStorage.getFounders(id), partnerReward);
        rewardVoters(_addr, creator, voterReward);
        getSuperNodeStorage().updateLastRewardHeight(id, block.number);
    }

    function removeMember(address _addr, uint _lockID) public override onlyMnSnAmContract {
        ISuperNodeStorage snStorage = getSuperNodeStorage();
        uint id = snStorage.addr2id(_addr);
        if(id == 0) {
            return;
        }
        address creator = snStorage.id2creator(id);
        ISuperNodeStorage.MemberInfo[] memory founders = snStorage.getFounders(id);
        uint len = founders.length;
        IAccountManager accountManager = getAccountManager();
        ISNVote snvote = getSNVote();
        for(uint i; i < len; i++) {
            if(founders[i].lockID == _lockID) {
                if(i == 0) { // lockID comes from creator
                    // unfreeze partner
                    for(uint k = 1; k < len; k++) {
                        accountManager.setRecordFreezeInfo(founders[k].lockID, address(0), 0);
                    }
                    // clear snvote
                    snvote.clearVoteOrApproval(_addr);
                }
                snStorage.removeMember(id, i);
                if(i == 0) {
                    emit SNDissolve(_addr, id, creator, _lockID);
                } else {
                    emit SNRemoveMember(_addr, id, founders[i].addr, _lockID);
                }
                return;
            }
        }
    }

    function changeAddress(address _addr, address _newAddr) public override {
        ISuperNodeStorage snStorage = getSuperNodeStorage();
        uint id = snStorage.addr2id(_addr);
        require(id != 0, "non-existent supernode");
        require(_newAddr != address(0), "invalid new address");
        require(_newAddr != msg.sender, "new address can't be caller");
        require(!snStorage.existNodeAddress(_newAddr), "existent new address");
        // require(!getSuperNodeStorage().existNodeFounder(_newAddr), "new address can't be founder of supernode and masternode");
        require(msg.sender == snStorage.id2creator(id), "caller isn't creator");
        snStorage.updateAddress(id, _newAddr);
        ISuperNodeStorage.MemberInfo[] memory founders = snStorage.getFounders(id);
        IAccountManager accountManager = getAccountManager();
        uint len = founders.length;
        for(uint i; i < len; i++) {
            accountManager.updateRecordFreezeAddr(founders[i].lockID, _newAddr);
        }

        // update voters' frozen addr
        ISNVote snvote = getSNVote();
        uint idNum = snvote.getIDNum(_addr);
        uint[] memory votedIDs;
        uint votedIDLen;
        if(idNum > 0) {
            uint batchNum = idNum / 100;
            if(idNum % 100 != 0) {
                batchNum++;
            }
            for(uint k; k < batchNum; k++) {
                votedIDs = snvote.getIDs(_addr, k * 100, 100);
                votedIDLen = votedIDs.length;
                for(uint m; m < votedIDLen; m++) {
                    accountManager.updateRecordVoteAddr(votedIDs[m], _newAddr);
                }
            }
        }
        snvote.updateDstAddr(_addr, _newAddr);
        emit SNAddressChanged(_addr, _newAddr);
    }

    function changeName(address _addr, string memory _name) public override {
        changeNameByID(getSuperNodeStorage().addr2id(_addr), _name);
    }

    function changeNameByID(uint _id, string memory _name) public override {
        ISuperNodeStorage snStorage = getSuperNodeStorage();
        address addr = snStorage.id2addr(_id);
        require(addr != address(0), "non-existent supernode");
        require(bytes(_name).length >= Constant.MIN_SN_NAME_LEN && bytes(_name).length <= Constant.MAX_SN_NAME_LEN, "invalid name");
        require(!snStorage.existName(_name), "existent name");
        require(msg.sender == snStorage.id2creator(_id), "caller isn't creator");
        snStorage.updateName(_id, _name);
    }

    function changeEnode(address _addr, string memory _enode) public override {
        changeEnodeByID(getSuperNodeStorage().addr2id(_addr), _enode);
    }

    function changeEnodeByID(uint _id, string memory _enode) public override {
        ISuperNodeStorage snStorage = getSuperNodeStorage();
        address addr = snStorage.id2addr(_id);
        require(addr != address(0), "non-existent supernode");
        string memory enode = compressEnode(_enode);
        require(bytes(enode).length >= Constant.MIN_NODE_ENODE_LEN && bytes(enode).length <= Constant.MAX_NODE_ENODE_LEN, "invalid enode");
        require(!snStorage.existNodeEnode(enode), "existent enode");
        require(msg.sender == snStorage.id2creator(_id), "caller isn't creator");
        string memory oldEnode = snStorage.id2enode(_id);
        snStorage.updateEnode(_id, enode);
        emit SNEnodeChanged(addr, enode, oldEnode);
    }

    function changeDescription(address _addr, string memory _description) public override {
        changeDescriptionByID(getSuperNodeStorage().addr2id(_addr), _description);
    }

    function changeDescriptionByID(uint _id, string memory _description) public override {
        ISuperNodeStorage snStorage = getSuperNodeStorage();
        address addr = snStorage.id2addr(_id);
        require(addr != address(0), "non-existent supernode");
        require(bytes(_description).length >= Constant.MIN_NODE_DESCRIPTION_LEN && bytes(_description).length <= Constant.MAX_NODE_DESCRIPTION_LEN, "invalid description");
        require(msg.sender == snStorage.id2creator(_id), "caller isn't creator");
        snStorage.updateDescription(_id, _description);
    }

    function changeIncentivePlan(uint _id, uint _creatorIncentive, uint _partnerIncentive, uint _voterIncentive) public override {
        ISuperNodeStorage snStorage = getSuperNodeStorage();
        address addr = snStorage.id2addr(_id);
        require(addr != address(0), "non-existent supernode");
        require(_creatorIncentive + _partnerIncentive + _voterIncentive == Constant.MAX_INCENTIVE, "invalid incentive");
        require(_creatorIncentive >= Constant.MIN_SN_CREATOR_INCENTIVE && _creatorIncentive <= Constant.MAX_SN_CREATOR_INCENTIVE, "creator incentive exceed 10%");
        require(_partnerIncentive >= Constant.MIN_SN_PARTNER_INCENTIVE && _partnerIncentive <= Constant.MAX_SN_PARTNER_INCENTIVE, "partner incentive is 40% - 50%");
        require(_voterIncentive >= Constant.MIN_SN_VOTER_INCENTIVE && _voterIncentive <= Constant.MAX_SN_VOTER_INCENTIVE, "creator incentive is 40% - 50%");
        require(msg.sender == snStorage.id2creator(_id), "caller isn't creator");
        snStorage.updateIncentivePlan(_id, _creatorIncentive, _partnerIncentive, _voterIncentive);
    }

    function changeIsOfficial(address _addr, bool _flag) public override onlyOwner {
        ISuperNodeStorage snStorage = getSuperNodeStorage();
        uint id = snStorage.addr2id(_addr);
        require(id != 0, "non-existent supernode");
        snStorage.updateIsOfficial(id, _flag);
    }

    function changeState(uint _id, uint _state) public override onlySuperNodeStateContract {
        ISuperNodeStorage snStorage = getSuperNodeStorage();
        address addr = snStorage.id2addr(_id);
        if(_state == Constant.NODE_STATE_INIT || addr == address(0)) {
            return;
        }
        uint disableHeight = snStorage.getDisableHeight(_id);
        uint oldState = snStorage.id2state(_id);
        if(oldState == Constant.NODE_STATE_DISABLE && block.number <= disableHeight + 2880 && _state != Constant.NODE_STATE_DISABLE) { // can't change 'disable' state until 1 day, unless new state is 'disable'
            return;
        }
        snStorage.updateState(_id, _state);
        emit SNStateUpdate(addr, _state, oldState);
    }

    function rewardCreator(address _addr, address _creator, uint _amount) internal {
        if(_amount == 0) {
            return;
        }
        address[] memory rewardAddrs = new address[](1);
        uint[] memory rewardAmounts = new uint[](1);
        uint[] memory rewardTypes = new uint[](1);
        rewardAddrs[0] = _creator;
        rewardAmounts[0] = _amount;
        rewardTypes[0] = Constant.REWARD_CREATOR;
        getAccountManager().reward{value: _amount}(rewardAddrs, rewardAmounts);
        emit SystemReward(_addr, Constant.REWARD_SN, rewardAddrs, rewardTypes, rewardAmounts);
    }

    function rewardFounders(address _addr, ISuperNodeStorage.MemberInfo[] memory founders, uint _amount) internal {
        if(_amount == 0) {
            return;
        }
        uint num;
        uint totalAmount;
        uint minAmount = getPropertyValue("supernode_min_amount") * Constant.COIN;
        uint len = founders.length;
        for(; num < len; num++) {
            if(totalAmount >= minAmount) {
                break;
            }
            totalAmount += founders[num].amount;
        }
        require(totalAmount >= minAmount, "invalid SuperNode, total amount less than min_amount");

        address[] memory rewardAddrs = new address[](num);
        uint[] memory rewardAmounts = new uint[](num);
        uint[] memory rewardTypes = new uint[](num);

        totalAmount = 0;
        for(uint i; i < num; i++) {
            rewardAddrs[i] = founders[i].addr;
            if(totalAmount + founders[i].amount <= minAmount) {
                rewardAmounts[i]= _amount * founders[i].amount / minAmount;
            } else {
                rewardAmounts[i]= _amount * (minAmount - totalAmount) / minAmount;
            }
            rewardTypes[i] = Constant.REWARD_PARTNER;
            totalAmount += founders[i].amount;
        }

        getAccountManager().reward{value: _amount}(rewardAddrs, rewardAmounts);
        emit SystemReward(_addr, Constant.REWARD_SN, rewardAddrs, rewardTypes, rewardAmounts);
    }

    function rewardVoters(address _addr, address _creator, uint _amount) internal {
        if(_amount == 0) {
            return;
        }
        address[] memory rewardAddrs;
        uint[] memory rewardAmounts;
        uint[] memory rewardTypes;
        ISNVote snvote = getSNVote();
        uint voterNum = snvote.getVoterNum(_addr);
        if(voterNum == 0) { // reward to creator when voterNum = 0
            rewardAddrs = new address[](1);
            rewardAmounts = new uint[](1);
            rewardTypes = new uint[](1);
            rewardAddrs[0] = _creator;
            rewardAmounts[0] = _amount;
            rewardTypes[0] = Constant.REWARD_VOTER;
            getAccountManager().reward{value: _amount}(rewardAddrs, rewardAmounts);
            emit SystemReward(_addr, Constant.REWARD_SN, rewardAddrs, rewardTypes, rewardAmounts);
            return;
        }

        uint totalVoteNum = snvote.getTotalVoteNum(_addr);
        uint batchNum = voterNum / 100;
        if(voterNum % 100 != 0) {
            batchNum++;
        }
        for(uint i; i < batchNum; i++) {
            address[] memory voterAddrs;
            uint[] memory voteNums;
            (voterAddrs, voteNums) = snvote.getVoters(_addr, 100*i, 100);

            rewardAddrs = new address[](voterAddrs.length);
            rewardAmounts = new uint[](voterAddrs.length);
            rewardTypes = new uint[](voterAddrs.length);

            uint totalAmount;
            for(uint k; k < voterAddrs.length; k++) {
                rewardAddrs[k] = voterAddrs[k];
                rewardAmounts[k] = _amount * voteNums[k] / totalVoteNum;
                rewardTypes[k] = Constant.REWARD_VOTER;
                totalAmount += rewardAmounts[k];
            }
            if(totalAmount != 0) {
                getAccountManager().reward{value: totalAmount}(rewardAddrs, rewardAmounts);
                emit SystemReward(_addr, Constant.REWARD_SN, rewardAddrs, rewardTypes, rewardAmounts);
            }
        }
    }

    function compressEnode(string memory _enode) internal pure returns (string memory) {
        bytes memory enodeBytes = bytes(_enode);
        uint len = enodeBytes.length;
        uint pos = len;
        for (uint i; i < len; i++) {
            if (enodeBytes[i] == "?") {
                pos = i;
                break;
            }
        }

        if (pos == 0) {
            return "";
        }

        if (pos == len) {
            return _enode;
        }

        bytes memory ret = new bytes(pos);
        for (uint i; i < pos; i++) {
            ret[i] = enodeBytes[i];
        }

        return string(ret);
    }
}