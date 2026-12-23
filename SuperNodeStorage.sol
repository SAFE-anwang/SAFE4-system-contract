// SPDX-License-Identifier: MIT
pragma solidity ^0.8.6;

import "./System.sol";
import "./utils/ArrayUtil.sol";

contract SuperNodeStorage is ISuperNodeStorage, System {
    uint public no; // supernode no.
    mapping(address => SuperNodeInfo) addr2info; // discard
    uint[] public ids;
    mapping(uint => address) public id2addr;
    mapping(string => address) name2addr; // discard
    mapping(string => address) enode2addr; // discard
    mapping(uint => uint) public id2disableHeight;

    mapping(uint => string) public id2name;
    mapping(uint => address) public id2creator;
    mapping(uint => string) public id2enode;
    mapping(uint => string) public id2description;
    mapping(uint => bool) public id2isOfficial;
    mapping(uint => uint) public id2state;
    mapping(uint => ISuperNodeStorage.MemberInfo[]) public id2founders;
    mapping(uint => ISuperNodeStorage.IncentivePlan) public id2incentivePlan;
    mapping(uint => bool) public id2isUnion;
    mapping(uint => uint) public id2lastRewardHeight;
    mapping(uint => uint) public id2createHeight;
    mapping(uint => uint) public id2updateHeight;

    mapping(address => uint) public addr2id;
    mapping(string => uint) public name2id;
    mapping(string => uint) public enode2id;

    mapping(address => uint[]) public creator2ids;
    mapping(address => mapping(uint => uint)) public creator2id2index;
    mapping(address => uint[]) public partner2ids;
    mapping(address => mapping(uint => uint)) public partner2id2index;

    function create(address _addr, bool _isUnion, uint _lockID, uint _amount, string memory _name, string memory _enode, string memory _description, IncentivePlan memory _incentivePlan, uint _unlockHeight) public override onlySuperNodeLogic {
        uint id = ++no;
        ids.push(id);

        id2addr[id] = _addr;
        id2name[id] = _name;
        id2creator[id] = tx.origin;
        id2enode[id] = _enode;
        id2description[id] = _description;
        id2isOfficial[id] = false;
        id2state[id] = Constant.NODE_STATE_INIT;
        id2founders[id].push(MemberInfo(_lockID, tx.origin, _amount, _unlockHeight));
        id2incentivePlan[id] = _incentivePlan;
        id2isUnion[id] = _isUnion;
        id2lastRewardHeight[id] = 0;
        id2createHeight[id] = block.number;
        id2updateHeight[id] = 0;

        addr2id[_addr] = id;
        name2id[_name] = id;
        enode2id[_name] = id;

        creator2ids[tx.origin].push(id);
        creator2id2index[tx.origin][id] = creator2ids[tx.origin].length;
    }

    function append(address _addr, uint _lockID, uint _amount, uint _unlockHeight) public override onlySuperNodeLogic {
        uint id = addr2id[_addr];
        id2founders[id].push(MemberInfo(_lockID, tx.origin, _amount, _unlockHeight));
        id2updateHeight[id] = block.number;
        if(tx.origin != id2creator[id]) {
            if(partner2id2index[tx.origin][id] == 0) {
                partner2ids[tx.origin].push(id);
                partner2id2index[tx.origin][id] = partner2ids[tx.origin].length;
            }
        }
    }

    function updateAddress(address _addr, address _newAddr) public override onlySuperNodeLogic {
        uint id = addr2id[_addr];
        id2addr[id] = _newAddr;
        id2updateHeight[id] = block.number;
        addr2id[_newAddr] = id;
        delete addr2id[_addr];
    }

    function updateName(address _addr, string memory _name) public override onlySuperNodeLogic {
        uint id = addr2id[_addr];
        string memory oldName = id2name[id];
        id2name[id] = _name;
        id2updateHeight[id] = block.number;
        name2id[_name] = id;
        delete name2id[oldName];
    }

    function updateEnode(address _addr, string memory _enode) public override onlySuperNodeLogic {
        uint id = addr2id[_addr];
        string memory oldEnode = id2enode[id];
        id2enode[id] = _enode;
        id2updateHeight[id] = block.number;
        enode2id[_enode] = id;
        delete enode2id[oldEnode];
    }

    function updateDescription(address _addr, string memory _description) public override onlySuperNodeLogic {
        uint id = addr2id[_addr];
        id2description[id] = _description;
        id2updateHeight[id] = block.number;
    }

    function updateIncentivePlan(address _addr, uint _creatorIncentive, uint _partnerIncentive, uint _voterIncentive) public override onlySuperNodeLogic {
        uint id = addr2id[_addr];
        id2incentivePlan[id] = IncentivePlan(_creatorIncentive, _partnerIncentive, _voterIncentive);
        id2updateHeight[id] = block.number;
    }

    function updateIsOfficial(address _addr, bool _flag) public override onlySuperNodeLogic {
        if(tx.origin != owner()) {
            return;
        }
        uint id = addr2id[_addr];
        id2isOfficial[id] = _flag;
        id2updateHeight[id] = block.number;
    }

    function updateState(address _addr, uint _state) public override onlySuperNodeLogic {
        uint id = addr2id[_addr];
        uint oldState = id2state[id];
        id2state[id] = _state;
        id2updateHeight[id] = block.number;
        if(_state ==Constant.NODE_STATE_DISABLE) {
            id2disableHeight[id] = block.number;
        } else {
            if(oldState == Constant.NODE_STATE_DISABLE) {
                id2disableHeight[id] = 0;
            }
        }
    }

    function removeMember(address _addr, uint _index) public override onlySuperNodeLogic {
        uint id = addr2id[_addr];
        if(_index == 0) {
            dissolve(id);
        } else {
            if(_index >= id2founders[id].length) {
                return;
            }
            for(uint i = _index; i < id2founders[id].length - 1; i++) { // by order
                id2founders[id][i] = id2founders[id][i + 1];
            }
            id2founders[id].pop();
            id2updateHeight[id] = block.number;
        }
    }

    function dissolve(uint _id) internal {
        // remove id
        uint pos;
        for(uint i; i < ids.length; i++) {
            if(ids[i] == _id) {
                pos = i;
                break;
            }
        }
        ids[pos] = ids[ids.length - 1];
        ids.pop();
        delete addr2id[id2addr[_id]];
        delete name2id[id2name[_id]];
        delete enode2id[id2enode[_id]];
        delete id2addr[_id];
        delete id2name[_id];
        delete id2creator[_id];
        delete id2enode[_id];
        delete id2description[_id];
        delete id2isOfficial[_id];
        delete id2state[_id];
        delete id2founders[_id];
        delete id2incentivePlan[_id];
        delete id2isUnion[_id];
        delete id2lastRewardHeight[_id];
        delete id2createHeight[_id];
        delete id2updateHeight[_id];
    }

    function updateLastRewardHeight(address _addr, uint _height) public override onlySuperNodeLogic {
        uint id = addr2id[_addr];
        id2lastRewardHeight[id] = _height;
        id2updateHeight[id] = block.number;
    }

    function updateFounderUnlockHeight(address _addr, uint _lockID, uint _unlockHeight) public override onlyAmContract {
        uint id = addr2id[_addr];
        for(uint i; i < id2founders[id].length; i++) {
            if(id2founders[id][i].lockID == _lockID) {
                id2founders[id][i].unlockHeight = _unlockHeight;
                return;
            }
        }
    }

    function getInfo(address _addr) public view override returns (SuperNodeInfo memory info) {
        return getInfoByID(addr2id[_addr]);
    }

    function getInfoByID(uint _id) public view override returns (SuperNodeInfo memory info) {
        info.id = _id;
        info.name = id2name[_id];
        info.addr = id2addr[_id];
        info.creator = id2creator[_id];
        info.enode = id2enode[_id];
        info.description = id2description[_id];
        info.isOfficial = id2isOfficial[_id];
        info.state = id2state[_id];
        info.founders = id2founders[_id];
        info.incentivePlan = id2incentivePlan[_id];
        info.isUnion = id2isUnion[_id];
        info.lastRewardHeight = id2lastRewardHeight[_id];
        info.createHeight = id2createHeight[_id];
        info.updateHeight = id2updateHeight[_id];
    }

    function getDisableHeight(uint _id) public view returns (uint) {
        return id2disableHeight[_id];
    }

    function getNum() public view override returns (uint) {
        return ids.length;
    }

    function getAll(uint _start, uint _count) public view override returns (address[] memory) {
        uint len = ids.length;
        require(len > 0, "insufficient quantity");
        require(_start < len, "invalid _start, exceed supernode number");
        require(_count > 0 && _count <= 100, "return 1-100 supernodes");

        address[] memory addrs = new address[](len);
        for(uint i; i < len; i++) {
            addrs[i] = id2addr[ids[i]];
        }
        uint[] memory voteNums = getSNVote().getTotalVoteNums(addrs);
        selectTopK(addrs, voteNums, voteNums.length);
        if(_start == 0 && _start + _count >= len) {
            return addrs;
        }

        uint num = _count;
        if(_start + _count >= len) {
            num = len - _start;
        }
        address[] memory ret = new address[](num);
        for(uint i; i < num; i++) {
            ret[i] = addrs[_start + i];
        }
        return ret;
    }

    function getAddrNum4Creator(address _creator) public view override returns (uint) {
        return creator2ids[_creator].length;
    }

    function getAddrs4Creator(address _creator, uint _start, uint _count) public view override returns (address[] memory) {
        uint[] memory creatorIDs = creator2ids[_creator];
        uint len = creatorIDs.length;
        require(len > 0, "insufficient quantity");
        require(_start < len, "invalid _start, must be in [0, getAddrNum4Creator())");
        require(_count > 0 && _count <= 100, "max return 100 supernodes");

        address[] memory addrs = new address[](len);
        for(uint i; i < len; i++) {
            addrs[i] = id2addr[creatorIDs[i]];
        }

        uint num = _count;
        if(_start + _count >= len) {
            num = len - _start;
        }
        address[] memory ret = new address[](num);
        for(uint i; i < num; i++) {
            ret[i] = addrs[_start + i];
        }
        return ret;
    }

    function getAddrNum4Partner(address _partner) public view override returns (uint) {
        return partner2ids[_partner].length;
    }

    function getAddrs4Partner(address _partner, uint _start, uint _count) public view override returns (address[] memory) {
        uint[] memory partnerIDs = partner2ids[_partner];
        uint len = partnerIDs.length;
        require(len > 0, "insufficient quantity");
        require(_start < len, "invalid _start, must be in [0, getAddrNum4Partner())");
        require(_count > 0 && _count <= 100, "max return 100 supernodes");

        address[] memory addrs = new address[](len);
        for(uint i; i < len; i++) {
            addrs[i] = id2addr[partnerIDs[i]];
        }

        uint num = _count;
        if(_start + _count >= len) {
            num = len - _start;
        }
        address[] memory ret = new address[](num);
        for(uint i; i < num; i++) {
            ret[i] = addrs[_start + i];
        }
        return ret;
    }

    function getTops() public view override returns (address[] memory) {
        uint minAmount = getPropertyValue("supernode_min_amount") * Constant.COIN;
        uint len = ids.length;
        address[] memory addrs = new address[](len);
        uint num;
        uint id;
        ISuperNodeStorage.MemberInfo[] memory founders;
        unchecked {
            for(uint i; i < len; i++) {
                id = ids[i];
                if(id2state[id] != Constant.NODE_STATE_START) {
                    continue;
                }
                uint lockAmount;
                founders = id2founders[id];
                // check creator
                if(block.number >= founders[0].unlockHeight) { // creator must be locked
                    continue;
                }
                lockAmount += founders[0].amount;
                // check partner
                uint foundersLen = founders.length;
                for(uint k = 1; k < foundersLen; k++) {
                    if(block.number < founders[k].unlockHeight) {
                        lockAmount += founders[k].amount;
                    }
                }
                if(lockAmount < minAmount) {
                    continue;
                }
                addrs[num] = id2addr[id];
                num++;
            }
        }

        if(num == 0) {
            return getOfficials();
        }

        uint[] memory voteNums = getSNVote().getTotalVoteNums(addrs);
        uint maxNum = getPropertyValue("supernode_max_num");
        uint m = num > maxNum ? maxNum : num;
        if (num > 1 && m > 0) {
            selectTopK(addrs, voteNums, m);
        }
        address[] memory ret = new address[](m);
        for(uint i; i < m; i++) {
            ret[i] = addrs[i];
        }
        return ret;
    }

    function getTops4Creator(address _creator) public view override returns (address[] memory ret) {
        address[] memory tops = getTops();
        uint len = tops.length;
        address[] memory addrs = new address[](len);
        uint num;
        address top;
        for(uint i; i < len; i++) {
            top = tops[i];
            if(id2creator[addr2id[top]] == _creator) {
                addrs[num++] = top;
            }
        }
        if(num > 0) {
            ret = new address[](num);
            for(uint i; i < num; i++) {
                ret[i] = addrs[i];
            }
        }
        return ret;
    }

    function getOfficials() public view override returns (address[] memory ret) {
        uint len = ids.length;
        address[] memory addrs = new address[](len);
        uint num;
        uint id;
        for(uint i; i < len; i++) {
            id = ids[i];
            if(id2isOfficial[id]) {
                addrs[num++] = id2addr[id];
            }
        }
        if(num > 0) {
            ret = new address[](num);
            for(uint i; i < num; i++) {
                ret[i] == addrs[i];
            }
        }
        return ret;
    }

    function exist(address _addr) public view override returns (bool) {
        return addr2id[_addr] != 0;
    }

    function existID(uint _id) public view override returns (bool) {
        return id2addr[_id] != address(0);
    }

    function existName(string memory _name) public view override returns (bool) {
        return name2id[_name] != 0;
    }

    function existEnode(string memory _enode) public view override returns (bool) {
        return enode2id[_enode] != 0;
    }

    function existLockID(address _addr, uint _lockID) public view override returns (bool) {
        uint id = addr2id[_addr];
        MemberInfo[] memory founders = id2founders[id];
        uint len = founders.length;
        for(uint i; i < len; i++) {
            if(founders[i].lockID == _lockID) {
                return true;
            }
        }
        return false;
    }

    function existFounder(address _founder) public view override returns (bool) {
        return creator2ids[_founder].length > 0 || partner2ids[_founder].length > 0;
    }

    function isValid(address _addr) public view override returns (bool) {
        uint id = addr2id[_addr];
        if(id == 0) {
            return false;
        }
        MemberInfo[] memory founders = id2founders[id];
        if(block.number >= founders[0].unlockHeight) { // creator must be locked
            return false;
        }
        uint lockAmount = founders[0].amount;
        uint len = founders.length;
        for(uint i = 1; i < len; i++) {
            if(block.number < founders[i].unlockHeight) {
                lockAmount += founders[i].amount;
            }
        }
        if(lockAmount < getPropertyValue("supernode_min_amount") * Constant.COIN) {
            return false;
        }
        return true;
    }

    function isFormal(address _addr) public view override returns (bool) {
        address[] memory tops = getTops();
        uint len = tops.length;
        for(uint i; i < len; i++) {
            if(_addr == tops[i]) {
                return true;
            }
        }
        return false;
    }

    function isUnion(address _addr) public view override returns (bool) {
        return id2isUnion[addr2id[_addr]];
    }

    function existNodeAddress(address _addr) public view override returns (bool) {
        return exist(_addr) || getMasterNodeStorage().exist(_addr);
    }

    function existNodeEnode(string memory _enode) public view override returns (bool) {
        return existEnode(_enode) || getMasterNodeStorage().existEnode(_enode);
    }

    function existNodeFounder(address _founder) public view override returns (bool) {
        // return existFounder(_founder) || getMasterNodeStorage().existFounder(_founder);
        return false;
    }

    function selectTopK(address[] memory _addrs, uint[] memory _votes, uint k) internal pure {
        uint n = _votes.length;
        if (n < 2 || k == 0) return;
        if (k > n) k = n;
        unchecked {
            for (uint i = 0; i < k; i++) {
                uint maxIdx = i;
                uint maxVote = _votes[i];
                for (uint j = i + 1; j < n; j++) {
                    uint v = _votes[j];
                    if (v > maxVote) {
                        maxVote = v;
                        maxIdx = j;
                    }
                }
                if (maxIdx != i) {
                    (_addrs[i], _addrs[maxIdx]) = (_addrs[maxIdx], _addrs[i]);
                    (_votes[i], _votes[maxIdx]) = (_votes[maxIdx], _votes[i]);
                }
            }
        }
    }
}