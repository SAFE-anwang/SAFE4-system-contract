// SPDX-License-Identifier: MIT
pragma solidity ^0.8.6;

import "./System.sol";
import "./utils/RewardUtil.sol";

contract SystemReward is ISystemReward, System {
    function reward(address _snAddr, uint _snAmount, address _mnAddr, uint _mnAmount, address _ppAddr, uint _ppAmount) public payable override {
        require(_snAddr == msg.sender, "caller != snAddr");
        require(isMN(_mnAddr), "not masternode");
        require(_ppAddr == Constant.PROPOSAL_ADDR, "invalid proposal contract");
        require(_snAmount + _mnAmount + _ppAmount == msg.value, "invalid amount");
        require(msg.value >= RewardUtil.getAllReward(block.number, getPropertyValue("block_space")), "invalid amount for all reward");
        getSuperNodeLogic().reward{value: _snAmount}(_snAddr);
        getMasterNodeLogic().reward{value: _mnAmount}(_mnAddr);
        getProposal().reward{value: _ppAmount}();
    }
}