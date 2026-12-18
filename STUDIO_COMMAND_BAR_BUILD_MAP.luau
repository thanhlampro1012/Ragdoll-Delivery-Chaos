-- DÁN ĐOẠN LỆNH NÀY VÀO THANH "COMMAND BAR" TRONG ROBLOX STUDIO (CHẾ ĐỘ EDIT)
-- Mục đích: Bung toàn bộ Đường Đèo Vật Lý 500M (5 Chặng, Cầu treo, Búa đập, Sàn băng, 5 Trạm Checkpoint)
-- ra cây Workspace để bạn chỉnh sửa thẩm mỹ 3D trước khi bấm Play!

local ServerScriptService = game:GetService("ServerScriptService")
local serverFolder = ServerScriptService:FindFirstChild("Server")
local builderModule = if serverFolder then serverFolder:FindFirstChild("CourseBuilder") else nil

if builderModule and builderModule:IsA("ModuleScript") then
	local freshClone = builderModule:Clone()
	freshClone.Parent = builderModule.Parent
	local ok, err = pcall(function()
		local CourseBuilder = require(freshClone) :: any
		-- Truyền true để xóa map cũ (nếu có) và dựng lại phiên bản đường đèo mới nhất; đổi thành false nếu muốn giữ nguyên trang trí tự chỉnh
		CourseBuilder.BuildCourse(true)
	end)
	freshClone:Destroy()
	if ok then
		print("[CommandBar] Da bung thanh cong DeliveryCourse 500M ra Workspace!")
	else
		warn("[CommandBar] Loi khi bung map: " .. tostring(err))
	end
else
	warn("[CommandBar] Hay mo file Ragdoll_Delivery_Chaos_MVP.rbxlx hoac ket noi Rojo truoc!")
end
