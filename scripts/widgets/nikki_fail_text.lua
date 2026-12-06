local FollowText = require("widgets/followtext")

local NikkiFailText = Class(FollowText, function(self, owner)
    FollowText._ctor(self, TALKINGFONT, 35, "")
    self.owner = owner

    if owner and owner.HUD and owner.HUD.inst then
        self:SetHUD(owner.HUD.inst)
    end

    self:SetTarget(owner)
    self:SetOffset(Vector3(0, -350, 0)) -- 负值向上，大约位于角色头顶正上方
    self.text:SetColour(1, 0.45, 0.45, 1)

    self._hide_task = nil
    self:Hide()
end)

function NikkiFailText:ShowMessage(msg, duration)
    if type(msg) ~= "string" or msg == "" then
        return
    end

    self.text:SetString(msg)
    self:Show()

    if self._hide_task ~= nil then
        self._hide_task:Cancel()
    end
    self._hide_task = self.inst:DoTaskInTime(duration or 1.5, function()
        self._hide_task = nil
        self:Hide()
    end)
end

return NikkiFailText
