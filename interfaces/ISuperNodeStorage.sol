// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

interface ISuperNodeStorage {
    struct MemberInfo {
        uint lockID; // lock id
        address addr; // member address
        uint amount; // lock amount
        uint unlockHeight; // unlock height
    }

    struct IncentivePlan {
        uint creator; // creator percent [0, 10%]
        uint partner; // partner percent [40%, 50%]
        uint voter; // voter percent [40%, 50%]
    }

    struct SuperNodeInfo {
        uint id; // supernode id
        string name; // supernode name
        address addr; // supernode address
        address creator; // creator address
        string enode; // supernode enode, contain node id & node ip & node port
        string description; // supernode description
        bool isOfficial; // official or not
        uint state; // supernode state information
        MemberInfo[] founders; // supernode founders
        IncentivePlan incentivePlan; // incentive plan
        bool isUnion; // union or not
        uint lastRewardHeight; // last reward height
        uint createHeight; // supernode create height
        uint updateHeight; // supernode update height
    }

    function create(address _addr, bool _isUnion, uint _lockID, uint _amount, string memory _name, string memory _enode, string memory _description, IncentivePlan memory _incentivePlan, uint _unlockHeight) external;
    function append(uint _id, uint _lockID, uint _amount, uint _unlockHeight) external;
    function updateAddress(uint _id, address _newAddr) external;
    function updateName(uint _id, string memory _name) external;
    function updateEnode(uint _id, string memory _enode) external;
    function updateDescription(uint _id, string memory _description) external;
    function updateIncentivePlan(uint _id, uint _creatorIncentive, uint _partnerIncentive, uint _voterIncentive) external;
    function updateIsOfficial(uint _id, bool _flag) external;
    function updateState(uint _id, uint _state) external;
    function removeMember(uint _id, uint _index) external;
    function updateLastRewardHeight(uint _id, uint _height) external;
    function updateFounderUnlockHeight(address _addr, uint _lockID, uint _unlockheight) external;

    function getInfo(address _addr) external view returns (SuperNodeInfo memory);
    function getInfoByID(uint _id) external view returns (SuperNodeInfo memory);
    function getDisableHeight(uint _id) external view returns (uint);

    function getNum() external view returns (uint);
    function getAll(uint _start, uint _count) external view returns (address[] memory);

    function getAddrNum4Creator(address _creator) external view returns (uint);
    function getAddrs4Creator(address _creator, uint _start, uint _count) external view returns (address[] memory);
    function getAddrNum4Partner(address _partner) external view returns (uint);
    function getAddrs4Partner(address _partner, uint _start, uint _count) external view returns (address[] memory);

    function getTops() external view returns (address[] memory);
    function getTops4Creator(address _creator) external view returns (address[] memory);

    function getOfficials() external view returns (address[] memory);

    function exist(address _addr) external view returns (bool);
    function existID(uint _id) external view returns (bool);
    function existName(string memory _name) external view returns (bool);
    function existEnode(string memory _enode) external view returns (bool);
    function existLockID(address _addr, uint _lockID) external view returns (bool);
    function existFounder(address _founder) external view returns (bool);

    function isValid(address _addr) external view returns (bool);
    function isFormal(address _addr) external view returns (bool);
    function isUnion(address _addr) external view returns (bool);

    function existNodeAddress(address _addr) external view returns (bool);
    function existNodeEnode(string memory _enode) external view returns (bool);
    function existNodeFounder(address _founder) external view returns (bool);

    function id2addr(uint _id) external view returns (address);
    function id2name(uint _id) external view returns (string memory);
    function id2creator(uint _id) external view returns (address);
    function id2enode(uint _id) external view returns (string memory);
    function id2description(uint _id) external view returns (string memory);
    function id2isOfficial(uint _id) external view returns (bool);
    function id2state(uint _id) external view returns (uint);
    function getFounders(uint _id) external view returns (MemberInfo[] memory);
    function getIncentivePlan(uint _id) external view returns (IncentivePlan memory);
    function id2isUnion(uint _id) external view returns (bool);
    function addr2id(address _addr) external view returns (uint);
}