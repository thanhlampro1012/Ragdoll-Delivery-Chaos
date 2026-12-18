--!strict
-- Quản lý khởi tạo và truy xuất an toàn toàn bộ RemoteEvent cho Game 07: Khiêng Hàng Vật Lý Co-op (v2.3 Cross-Audited)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RemotesInit = {}

local REMOTE_NAMES = {
	"DeliveryStateUpdate", -- Server -> Client: Tiến độ Mét, Độ bền thùng, Số người đang khiêng, Tên chặng
	"CarrierActionRequest", -- Client -> Server: Tháo/Nối dây nhanh [R], Kích hoạt Balô Phản Lực [Q], Đẩy Trêu Bạn [G]
	"ClientImpulseEvent", -- Server -> Client: Thi hành xung lực Ragdoll / Gió tạt / Dây căng / Phản lực ngay trên Client sở hữu nhân vật!
	"BuyUpgradeRequest", -- Client -> Server: Mua nâng cấp bằng Xu Giao Hàng
	"ShopPurchaseRequest", -- Client -> Server: Mua Gamepass / Developer Product
	"PlayerPerksSync", -- Server -> Client: Đồng bộ Jetpack, Lượt Troll, Găng tay, Giày đinh, Skin Dây & Số dư Xu
	"GameBannerAlert", -- Server -> Client: Thông báo hài hước / Cảnh báo gió đèo / Checkpoint / Nổ kiện hàng
	"WindAlertEvent", -- Server -> Client: Cảnh báo sớm 2s & La Bàn Mũi Tên hướng Gió Đèo (-1 Trái / +1 Phải)
	"DeliverySummaryEvent", -- Server -> Client: Bảng Tổng Kết Hợp Đồng Đỉnh Đèo 500M trong 10s nghỉ chuyển chuyến
	"RopeSkinRequest", -- Client -> Server: Mở khóa / Trang bị Hiệu Ứng Dây Thừng cá nhân bằng Xu hoặc Dây VIP
	"RedeemCodeRequest", -- Client -> Server: Nhập Giftcode cộng đồng nhận Xu / Lượt Đẩy Bạn
	"QuestClaimRequest", -- Client -> Server: Nhận thưởng Xu Giao Hàng từ Nhiệm Vụ Hàng Ngày đã hoàn thành
}

function RemotesInit.GetFolder(): Folder
	local folder = ReplicatedStorage:FindFirstChild("Remotes") :: Folder?
	if not folder then
		if RunService:IsServer() then
			local created = Instance.new("Folder")
			created.Name = "Remotes"
			created.Parent = ReplicatedStorage
			folder = created
		else
			folder = ReplicatedStorage:WaitForChild("Remotes") :: Folder
		end
	end

	if RunService:IsServer() and folder then
		for _, remoteName in ipairs(REMOTE_NAMES) do
			if not folder:FindFirstChild(remoteName) then
				local remote = Instance.new("RemoteEvent")
				remote.Name = remoteName
				remote.Parent = folder
			end
		end
	end

	return folder :: Folder
end

function RemotesInit.GetEvent(name: string): RemoteEvent
	local folder = RemotesInit.GetFolder()
	if RunService:IsServer() then
		local existing = folder:FindFirstChild(name) :: RemoteEvent?
		if existing then
			return existing
		end
		local created = Instance.new("RemoteEvent")
		created.Name = name
		created.Parent = folder
		return created
	else
		return folder:WaitForChild(name) :: RemoteEvent
	end
end

return RemotesInit
