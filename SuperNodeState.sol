// SPDX-License-Identifier: MIT
pragma solidity ^0.8.6;

import "./System.sol";

contract SuperNodeState is INodeState, System {
    mapping(uint => address[]) id2addrs;
    mapping(uint => uint[]) id2states;
    mapping(address => uint) sn2height;

    mapping(uint => mapping(address => uint)) id2addr2state;

    bool internal lock; // re-entrant lock
    modifier noReentrant() {
        require(!lock, "Error: reentrant call");
        lock = true;
        _;
        lock = false;
    }

    function upload(uint[] memory _ids, uint[] memory _states) public override noReentrant {
        uint len = _ids.length;
        require(len > 0, "empty ids");
        require(len <= 20, "too more ids");
        require(len == _states.length, "id list isn't matched with state list");

        uint state;
        for(uint i; i < len; i++) {
            state = _states[i];
            if(state == Constant.NODE_STATE_INIT) {
                revert("contain invalid state: 0");
            }
            if(state == Constant.NODE_STATE_DISABLE) {
                revert("temporarily pause update status");
            }
        }

        ISuperNodeStorage snStorage = getSuperNodeStorage();
        address[] memory sns = snStorage.getTops();
        uint snLen = sns.length;
        bool flag = false;
        for(uint i; i < snLen; i++) {
            if(msg.sender == sns[i]) {
                flag = true;
                break;
            }
        }
        require(flag, "invalid caller for upload");

        uint id;
        for(uint i; i < len; i++) {
            id = _ids[i];
            state = _states[i];
            if(snStorage.id2addr(id) == address(0) || snStorage.id2state(id) == state) {
                continue;
            }
            id2addr2state[id][msg.sender] = state;
            if(update(id, state, sns)) {
                break;
            }
        }
    }

    function get(uint _id) public view override returns (StateEntry[] memory) {
        address[] memory sns = getSuperNodeStorage().getTops();
        StateEntry[] memory ret = new StateEntry[](sns.length);
        for(uint i; i < ret.length; i++) {
            ret[i] = StateEntry(sns[i], id2addr2state[_id][sns[i]]);
        }
        return ret;
    }

    function getByAddr(uint _id, address _addr) public view override returns(uint) {
        return id2addr2state[_id][_addr];
    }

    function update(uint _id, uint _state, address[] memory _sns) internal returns(bool) {
        uint num;
        for(uint i; i < _sns.length; i++) {
            if(_state == id2addr2state[_id][_sns[i]]) {
                num+=1;
            }
        }
        if(num > _sns.length * 2 /3) {
            getSuperNodeLogic().changeState(_id, _state);
            for(uint i; i < _sns.length; i++) {
                id2addr2state[_id][_sns[i]] = 0;
            }
            return true;
        }
        return false;
    }
}