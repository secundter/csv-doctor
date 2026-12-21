# CSV Doctor

[![MoonBit checks](https://github.com/secundter/csv-doctor/actions/workflows/check.yml/badge.svg)](https://github.com/secundter/csv-doctor/actions/workflows/check.yml)

用 MoonBit 在内存中检查 CSV 并生成可撤销的字节补丁。只处理调用方传入的数据，不读写用户文件，不调用网络服务。项目为独立实现，采用 [MIT](LICENSE) 许可，代码、测试及文档使用了 AI 辅助。

## 快速运行

安装 [MoonBit 工具链](https://www.moonbitlang.com/download/) 和 Git，打开终端运行以下命令。无需下载第三方数据或申请 API 密钥。

```sh
git clone https://github.com/secundter/csv-doctor.git
cd csv-doctor
moon check
moon build
moon test
```

只看端到端示例可运行 `moon test demo.mbt`。示例使用断言检查结果，不会改写用户数据文件。参见 [demo.mbt](demo.mbt)。

## 两种处理结果

| 输入记录（原分隔符为分号） | 转成逗号分隔 | 原因 |
| --- | --- | --- |
| `1;"12,50"` | `1,"12,50"` | 引号内的逗号是数据，字段边界保持不变 |
| `1;12,50` | 拒绝并返回 None | 直接替换会把两列变成三列 |

```moonbit
let src = b"1;\"12,50\""
match plan_delimiter(src, b';', b',') {
  None => println("Manual review required")
  Some(edits) => println(apply_all(src, edits))
}
```

## 接口与边界

- `audit(input, delimiter)` 以第一条逻辑记录的列数为基准。行列号从 1 开始，字节偏移从 0 开始。返回 None 表示引号或分隔符无效，Some([]) 表示未发现下列三类问题。
- `WrongWidth(行, 行首偏移, 预期列数, 实际列数)` 定位缺列或多列。引号内换行不另算记录，CRLF 只算一次换行。
- `EmptyField(行, 列, 字段偏移)` 标出空字段和双引号括起的空字符串。空格仍算数据。
- `DuplicateRow(行, 行首偏移, 首次出现行)` 按原始记录字节比较，不含行尾换行符。首行也参与比较。重复行仅标记，不自动删除。
- `separators` 返回引号外分隔符的字节位置。`plan_delimiter` 生成补丁前后比较字段边界。不会猜测分隔符或自动改写引号。
- `apply_all` 按原始偏移升序接收无重叠补丁。任一目标不匹配则整体失败。只校验待修改位置，请使用同一份输入并保留原件。
- `undo_plan(original, edits)` 根据原始输入计算新偏移，支持插入、删除和变长替换。对转换结果调用 `apply_all(converted, reverse)` 还原原始字节。

输入应使用 ASCII 兼容编码和单字节 ASCII 分隔符。暂不处理编码转换、字段类型推断、跨文件去重或超大文件流式读写。重复检测会在内存中保留不同记录的原始内容。

## 验证

[持续集成](.github/workflows/check.yml) 在每次推送和拉取请求时运行检查、构建和测试。测试覆盖多行引号、双引号转义、空值、重复行、分隔符冲突、越界与过期补丁、批量回滚和 27 组字段组合。
