// SPDX-License-Identifier: MIT
pragma solidity ^0.8.6;

import "./System.sol";
import "./utils/ArrayUtil.sol";

contract SuperNodeStorage is ISuperNodeStorage, System {
    uint no; // supernode no.
    mapping(address => SuperNodeInfo) addr2info; // discard
    uint[] ids;
    mapping(uint => address) id2addr;
    mapping(string => address) name2addr; // discard
    mapping(string => address) enode2addr; // discard
    mapping(uint => uint) id2disableHeight;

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
    mapping(address => mapping(uint => uint)) creator2id2index;
    mapping(address => uint[]) public partner2ids;
    mapping(address => mapping(uint => uint)) partner2id2index;

    function init() public {
        require(msg.sender == address(0xAC110c0f70867F77D9d230e377043F52480A0B7d), "invalid caller");
        uint id;
        for(uint i; i < ids.length; i++) {
            id = ids[i];
            SuperNodeInfo memory info = addr2info[id2addr[id]];
            id2name[id] = info.name;
            id2creator[id] = info.creator;
            id2enode[id] = info.enode;
            id2description[id] = info.description;
            id2isOfficial[id] = info.isOfficial;
            id2state[id] = info.state;
            for(uint k; k < info.founders.length; k++) {
                id2founders[id].push(info.founders[k]);
            }
            id2incentivePlan[id] = info.incentivePlan;
            id2isUnion[id] = info.isUnion;
            id2lastRewardHeight[id] = info.lastRewardHeight;
            id2createHeight[id] = info.createHeight;
            id2updateHeight[id] = info.updateHeight;

            addr2id[info.addr] = id;
            name2id[info.name] = id;
            enode2id[info.enode] = id;

            if(creator2id2index[info.creator][id] == 0) {
                creator2ids[info.creator].push(id);
                creator2id2index[info.creator][id] = creator2ids[info.creator].length;
            }
            for(uint k = 1; k < info.founders.length; k++) {
                if(info.founders[k].addr == info.creator) {
                    continue;
                }
                if(partner2id2index[info.founders[k].addr][id] == 0) {
                    partner2ids[info.founders[k].addr].push(id);
                    partner2id2index[info.founders[k].addr][id] = partner2ids[info.founders[k].addr].length;
                }
            }
        }
    }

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
        name2addr[id2name[id]] = _newAddr;
        enode2addr[id2enode[id]] = _newAddr;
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

    function getInfo(address _addr) public view override returns (SuperNodeInfo memory) {
        return addr2info[_addr];
    }

    function getInfoByID(uint _id) public view override returns (SuperNodeInfo memory) {
        return addr2info[id2addr[_id]];
    }

    function getDisableHeight(uint _id) public view returns (uint) {
        return id2disableHeight[_id];
    }

    function getNum() public view override returns (uint) {
        return ids.length;
    }

    function getAll(uint _start, uint _count) public view override returns (address[] memory) {
        require(ids.length > 0, "insufficient quantity");
        require(_start < ids.length, "invalid _start, exceed supernode number");
        require(_count > 0 && _count <= 100, "return 1-100 supernodes");

        address[] memory addrs = new address[](ids.length);
        for(uint i; i < ids.length; i++) {
            addrs[i] = id2addr[ids[i]];
        }
        sortByVoteNum(addrs, 0, ids.length - 1);
        if(_start == 0 && _start + _count >= ids.length) {
            return addrs;
        }

        uint num = _count;
        if(_start + _count >= ids.length) {
            num = ids.length - _start;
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
        uint addrNum = creator2ids[_creator].length;
        require(addrNum > 0, "insufficient quantity");
        require(_start < addrNum, "invalid _start, must be in [0, getAddrNum4Creator())");
        require(_count > 0 && _count <= 100, "max return 100 supernodes");

        address[] memory addrs = new address[](addrNum);
        for(uint i; i < addrNum; i++) {
            addrs[i] = id2addr[creator2ids[_creator][i]];
        }

        uint num = _count;
        if(_start + _count >= addrNum) {
            num = addrNum - _start;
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
        uint addrNum = partner2ids[_partner].length;
        require(addrNum > 0, "insufficient quantity");
        require(_start < addrNum, "invalid _start, must be in [0, getAddrNum4Partner())");
        require(_count > 0 && _count <= 100, "max return 100 supernodes");

        address[] memory addrs = new address[](addrNum);
        for(uint i; i < addrNum; i++) {
            addrs[i] = id2addr[partner2ids[_partner][i]];
        }

        uint num = _count;
        if(_start + _count >= addrNum) {
            num = addrNum - _start;
        }
        address[] memory ret = new address[](num);
        for(uint i; i < num; i++) {
            ret[i] = addrs[_start + i];
        }
        return ret;
    }

    function getTops() public view override returns (address[] memory) {
        uint minAmount = getPropertyValue("supernode_min_amount") * Constant.COIN;
        address[] memory addrs = new address[](ids.length);
        uint num;
        for(uint i; i < ids.length; i++) {
            address addr = id2addr[ids[i]];
            SuperNodeInfo memory info = addr2info[addr];
            if(info.state != Constant.NODE_STATE_START) {
                continue;
            }
            uint lockAmount;
            // check creator
            if(block.number >= info.founders[0].unlockHeight) { // creator must be locked
                continue;
            }
            lockAmount += info.founders[0].amount;
            // check partner
            for(uint k = 1; k < info.founders.length; k++) {
                if(block.number < info.founders[k].unlockHeight) {
                    lockAmount += info.founders[k].amount;
                }
            }
            if(lockAmount < minAmount) {
                continue;
            }
            addrs[num++] = addr;
        }

        if(num == 0) {
            return getOfficials();
        }

        if(num > 1) {
            // sort by vote number
            sortByVoteNum(addrs, 0, num - 1);
        }

        // get top, max: MAX_NUM
        uint maxNum = getPropertyValue("supernode_max_num");
        if(num > maxNum) {
            num = maxNum;
        }
        address[] memory ret = new address[](num);
        for(uint i; i < num; i++) {
            ret[i] = addrs[i];
        }
        return ret;
    }

    function getTops4Creator(address _creator) public view override returns (address[] memory ret) {
        address[] memory tops = getTops();
        uint num;
        address[] memory addrs = new address[](tops.length);
        for(uint i; i < tops.length; i++) {
            if(id2creator[addr2id[tops[i]]] == _creator) {
                addrs[num++] = tops[i];
            }
        }
        if(num == 0) {
            return ret;
        }
        ret = new address[](num);
        for(uint i; i < num; i++) {
            ret[i] = addrs[i];
        }
    }

    function getOfficials() public view override returns (address[] memory ret) {
        uint num;
        address[] memory addrs = new address[](ids.length);
        for(uint i; i < ids.length; i++) {
            if(id2isOfficial[ids[i]]) {
                addrs[num++] = id2addr[ids[i]];
            }
        }
        if(num == 0) {
            return ret;
        }
        ret = new address[](num);
        for(uint i; i < num; i++) {
            ret[i] == addrs[i];
        }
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
        for(uint i; i < id2founders[id].length; i++) {
            if(id2founders[id][i].lockID == _lockID) {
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
        if(block.number >= id2founders[id][0].unlockHeight) { // creator must be locked
            return false;
        }
        uint lockAmount = id2founders[id][0].amount;
        for(uint i = 1; i < id2founders[id].length; i++) {
            if(block.number < id2founders[id][i].unlockHeight) {
                lockAmount += id2founders[id][i].amount;
            }
        }
        if(lockAmount < getPropertyValue("supernode_min_amount") * Constant.COIN) {
            return false;
        }
        return true;
    }

    function isFormal(address _addr) public view override returns (bool) {
        address[] memory tops = getTops();
        for(uint i; i < tops.length; i++) {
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

    function sortByVoteNum(address[] memory _arr, uint _left, uint _right) internal view {
        uint i = _left;
        uint j = _right;
        if (i == j) return;
        address middle = _arr[_left + (_right - _left) / 2];
        while(i <= j) {
            while(getSNVote().getTotalVoteNum(_arr[i]) > getSNVote().getTotalVoteNum(middle)) i++;
            while(getSNVote().getTotalVoteNum(middle) > getSNVote().getTotalVoteNum(_arr[j]) && j > 0) j--;
            if(i <= j) {
                (_arr[i], _arr[j]) = (_arr[j], _arr[i]);
                i++;
                if(j != 0) j--;
            }
        }
        if(_left < j)
            sortByVoteNum(_arr, _left, j);
        if(i < _right)
            sortByVoteNum(_arr, i, _right);
    }
}