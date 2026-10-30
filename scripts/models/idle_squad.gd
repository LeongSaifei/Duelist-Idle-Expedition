extends RefCounted
## 一个挂机位：一支队伍守着一关，一场接一场地刷下去。
##
## 为什么单独一个类：并发挂机之后每个位子各有一份 `Expedition` 实例。
## 用下标去索引 provider 里的一排平行数组（runs / clocks / texts / stages…），
## 只要有一处写错下标，就会变成"2 号位的按钮在操作 3 号位"。位子是一个对象，
## 状态就跟着对象走，不存在错位。
##
## 这一层只管"这个位子的运行态"（打哪关、停多久、上一场战报）。
## 发奖、开打前的合法性校验、编队怎么分配都在 `ExpeditionProvider` —— 那里才有 model。

const Expedition = preload("res://scripts/models/expedition.gd")

## 位子序号（0 起），只用于显示"挂机 1 / 挂机 2"与编队分配顺序。
var index := 0
## 这个位子的编队（成员槽位号）。**同一个成员不能同时出现在两个位子里**。
var party: Array = []
## 现在刷的是哪一关（线性下标）。-1 = 还没选关。
var stage_index := -1
## 战斗实例。一位一个，互不干扰：1 号位打到第 3 波时 2 号位可能刚开局。
var run := Expedition.new()
## 打完是否自动继续。true = 挂机中；false = 停在结算，等玩家自己动手。
var auto := true
## 战后小憩还剩几秒。> 0 表示结算面板正停在屏幕上，到点自动开下一场。
var repeat_clock := 0.0
## 首通之后要自动推进到的关卡下标；-1 = 原地继续刷（重复刷 / 打输了都是这个）。
var pending_next := -1
## 最近一帧的结算快照（含 settlement 块）。界面切回来时要能看到"刚才打成什么样"。
var last: Dictionary = {}
## 给玩家看的一句话：胜利战报、失败建议、或者"为什么打不了"。
var result_text := ""
var wins := 0
var losses := 0
## 这一场用的随机种子。由 provider 在开打前发号（每个位子各递增），
## 所以同一个位子连着刷不会因为种子相同而变成"同一场重播"。
var seed := 1


func active() -> bool:
	return run.active()


## 清掉运行态，**不碰**编队与关卡：中止、换关、重置都共用这一条。
func reset_run() -> void:
	run = Expedition.new()
	repeat_clock = 0.0
	pending_next = -1
	last = {}
