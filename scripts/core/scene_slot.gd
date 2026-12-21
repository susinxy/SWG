class_name SceneSlot
extends RefCounted
# E62场景槽(主人12-21批): 美术内容层的第三种母语=PackedScene。
# 机制: 表里填 scene_path → 美术的.tscn实例化上位; 空/加载失败 → 代码灰盒兜底。
# 数据注入契约: 美术场景里用"命名节点"当接口(如 label_level/anchor_muzzle), 代码按名灌数据/挂事件。
# 纪律: 路径填了但文件不存在=大声报错(发布零静默), 不做"假装没填"。

static func instantiate_or(path: String, fallback: Node, ctx: Node) -> Node:
	if path == "":
		return fallback
	if not ResourceLoader.exists(path):
		push_error("E62场景槽: 路径不存在 '" + path + "' ——填了就必须有货(零静默), 本次以灰盒兜底并大声报错")
		return fallback
	var res: PackedScene = load(path)
	if res == null:
		push_error("E62场景槽: 加载失败 " + path + " (资源损坏/非PackedScene?)")
		return fallback
	var inst: Node = res.instantiate()
	if inst == null:
		push_error("E62场景槽: 实例化失败 " + path)
		return fallback
	return inst

# 命名接口: 在美术场景树里按名字找节点(深度优先), 找不到=报错点名(契约违约)
static func find_iface(root: Node, node_name: String) -> Node:
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if String(n.name) == node_name:
			return n
		stack.append_array(n.get_children())
	push_error("E62场景槽: 场景 '" + str(root.name) + "' 缺少命名接口节点 '@" + node_name + "' (数据注入落空, 契约违约)")
	return null
