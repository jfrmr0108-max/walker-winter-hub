print("STEP 1: script started")

local Players = game:GetService("Players")
local lp = Players.LocalPlayer
print("STEP 2: lp =", lp and lp.Name or "nil")

local parent = game:GetService("CoreGui")
local ok = pcall(function()
    local f = Instance.new("Folder")
    f.Parent = parent
    f:Destroy()
end)
if not ok then
    parent = lp:WaitForChild("PlayerGui")
end
print("STEP 3: parent =", parent:GetFullName())

local gui = Instance.new("ScreenGui")
gui.Name = "WALKER_TEST_GUI"
gui.ResetOnSpawn = false
gui.Parent = parent

local btn = Instance.new("TextButton")
btn.Size = UDim2.new(0, 140, 0, 50)
btn.Position = UDim2.new(0.5, -70, 0.2, 0)
btn.BackgroundColor3 = Color3.fromRGB(14, 135, 215)
btn.TextColor3 = Color3.new(1, 1, 1)
btn.Font = Enum.Font.GothamBold
btn.TextSize = 14
btn.Text = "WALKER OK"
btn.Parent = gui

print("STEP 4: GUI created")
