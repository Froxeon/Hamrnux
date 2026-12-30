# Hamrnux

一门 C++ 风格的系统级编译语言。整条工具链（词法器、预处理器、模块加载器、语法分析器、代码生成器、汇编器、链接器）全部用 Hamrnux 自己写，**没有一行 C++**，也不依赖任何第三方库。

- 当前版本：**Hamrnux 27**（`hnxc 27.0.0`），设计定型 2027-01-10、发布 2027-01-20，后续按三年一版推进（27 → 30 → 33）
- 语言规范：[语言规范.md](语言规范.md)
- 变更记录：[CHANGELOG.md](CHANGELOG.md)
- 许可：[MIT](LICENSE)
- 编译器：`hnxc`，**自举**（自举固定点已达成：编译器编出的编译器再编自己，产出的 exe 逐字节相同）

## 目录结构

```
Hamrnux/
  语言规范.md            语言规范（权威文档）
  CHANGELOG.md           版本变更记录
  LICENSE                MIT
  打包.ps1               出发布包：自举编 hnxc → 组 dist/Hamrnux27 → 压缩
  lib/                   标准库（纯 Hamrnux 写的模块：向量 / 栈 / 队列 / 链表 / 映射 / 字符串）
  examples/              九个可以直接跑的示例（见 examples/README.md）
  tests/                 编译器源码 + 用例 + 回归与对拍脚本
  bin/                   编译产物（bin/hnxc.exe 是自举种子）
  dist/                  发布包输出（打包.ps1 生成）
```

编译器的源码就是 `tests/` 下那几个 `.hamr` 模块（规模见下节「编译器的七个模块」），`tests/` 同时还是用例目录和回归脚本目录 —— 这份包自己编自己，不需要另装一套别的语言的实现。

## 构建编译器（自举）

发布包里的 `bin\hnxc.exe` 就是自举产出，日常不用重建。改过 `tests/` 下任一编译器模块后，用它当种子编一次：

```powershell
bin\hnxc.exe tests\代码.hamr -I tests -I lib -o bin\hnxc.new.exe
Move-Item bin\hnxc.new.exe bin\hnxc.exe -Force
```

一条命令出整包：`pwsh -NoProfile -File 打包.ps1` —— 自举重建 `hnxc`、把 `bin` / `lib` / `examples` / `tests` / 文档组进 `dist/Hamrnux27`，再压成 `dist/Hamrnux27.zip`。

整条链只需要一个能跑的 `hnxc.exe` 当种子，之后是 `hnxc` 编 `tests/代码.hamr` → 新一代 `hnxc` → 再编自己。第 N 代和第 N+1 代产出的 exe **逐字节相同**（自举固定点），所以种子可以一直用同一份，不需要回头找 C++ 版。

### 编译器的七个模块

| 模块 | 行数 | 职责 |
| --- | --- | --- |
| `tests/词法库.hamr` | 4386 | 词法分析：UTF-8、注释、续行、全角标点表、数字与后缀、字符串全部转义、字符字面量、中文标识符、关键字、标点 |
| `tests/预处理.hamr` | 659 | 预处理：无参宏 + 带参宏，隐藏集合防递归、同名同内容可重定义 |
| `tests/模块加载.hamr` | 313 | 模块加载：`.` → 目录、先查导入方目录再查 `-I`、去重、环检测并打印链路 |
| `tests/语法库.hamr` | 2926 | 语法分析：递归下降、完整优先级表、`def:` 家族、`loop:`、`switch`、类型定义、成员函数、泛型形参 + 单态化 |
| `tests/代码库.hamr` | 4379 | 代码生成：x86-64（GAS Intel 语法）、Win64 调用约定、槽位与临时区、字符串池、生命周期、sret、方法符号、泛型实例发射 |
| `tests/后端库.hamr` | 2005 | 汇编器 + 链接器：`.s` → PE32+ exe，导入表按需生成、`mainCRTStartup` 桩 |
| `tests/代码.hamr` | 1933 | 驱动：DFS 加载模块 → 预处理 → 解析 → 代码生成 → 后端；`-o` / `-I` / `--asm` / `--gnu` / `--version` / `--help` |

`tests/词法.hamr`、`tests/语法.hamr` 这类是各层的单独驱动，回归脚本用它们做分层对拍。

## 安装与运行（发布包）

解压 `Hamrnux27.zip` 之后：

| 路径 | 内容 |
| --- | --- |
| `bin\hnxc.exe` | 编译器本体，本身就是 Hamrnux 写、Hamrnux 编出来的，自带汇编器与链接器，不需要 `g++` / `as.exe` / `ld.exe` |
| `hnxc.cmd` | 包装脚本：只是为了在当前目录下少打一截路径，`hnxc.cmd x.hamr` 等价于 `bin\hnxc.exe x.hamr` |
| `lib\` | 标准库模块，编译时加 `-I lib` |
| `examples\` | 九个示例，`examples\README.md` 里写了每个的期望输出 |
| `tests\` | 回归与对拍脚本，`pwsh -NoProfile -File tests\回归.ps1 -Exe bin\hnxc.exe -Src tests` |

编译第一个程序：

```powershell
.\hnxc.cmd examples\Hello.hamr -o hello.exe
.\hello.exe
```

**前置条件**：没有。`hnxc.exe` 自带汇编器和链接器：`.hamr` → x86-64 汇编 → PE32+ 可执行文件，全程在进程内完成，目标机器上不需要 MSYS2、MinGW 或任何 C/C++ 工具链。运行时只用系统自带的 `msvcrt.dll`（`printf`、`malloc`、`fopen` 这些都在里面），Windows 7 及以上都能跑。

需要和经典工具链对照时，加 `--gnu` 就走老路：写 `.s`、调 `g++ -c`、再 `g++` 链接，那时才要求 `g++` 在 `PATH` 上（或装在 `C:\msys64\ucrt64\bin\`）。

## 模块导入

一个源文件就是一个模块，模块名默认取文件名（`工具.hamr` → 模块 `工具`），可以用 `module 名字;` 覆盖。

```c
// demo/工具.hamr
pub def:int 平方(int x) { return x * x; }        // pub：对外可见
def:int 秘密() { return 42; }                    // 没 pub：模块私有

// 主程序
include demo.工具;              // 导入整个模块（点号换成目录分隔符）
from demo.工具 include 平方;     // 只把某个 pub 名字引入当前作用域

def:int main()
{
    print(工具.平方(7));         // 限定名调用
    print(平方(3));              // from 导入后可以直接写
    return 0;
}
```

规则：

- `include a.b.c;` → 查找 `a/b/c.hamr`，先在**当前文件所在目录**找，再依次找 `-I` 目录。
- 跨模块只见签名：没标 `pub` 的函数对外等于不存在。
- 导入幂等（同一文件只解析一次），**禁止循环导入**（报 `error: circular import detected: a.hamr → b.hamr → a.hamr`）。
- `from` 只给列出的名字，不授予 `工具.xxx` 这种限定访问；要写限定名就 `include`。
- 两个模块导出同名函数时直接写名字会报歧义，用限定名解决。
- 宏不跨模块：每个文件各自预处理。

## 用法

```powershell
# 看解析出来的语法树（S 表达式，一行一个声明；不生成代码、不链接）
.\bin\hnxc.exe --ast tests\hello.hamr

# 只看生成的汇编
.\bin\hnxc.exe --asm tests\hello.hamr

# 编译成 exe（默认输出到源文件旁边）
.\bin\hnxc.exe tests\hello.hamr
.\tests\hello.exe

# 追加模块查找目录（可写多次）
.\bin\hnxc.exe -I tests\demo tests\withI.hamr

# 改回用外部 g++ 汇编和链接（对照用；默认走内建汇编器 + 链接器）
.\bin\hnxc.exe --gnu tests\hello.hamr
```

后端是**自研的**：`hnxc` 把生成的汇编喂给自己的汇编器和链接器（`tests/后端库.hamr`），直接写出 PE32+ 可执行文件，不需要 `g++`。`--gnu` 是给对照和排错留的备用路径。

要看 token 流和宏展开后的 token，编译这两个分层驱动：

```powershell
bin\hnxc.exe tests\词法.hamr   -I tests -o 词法.exe
bin\hnxc.exe tests\预处理.hamr -I tests -o 预处理.exe
.\词法.exe tests\hello.hamr          # 行:列|种类|字节数|校验和
.\预处理.exe tests\macro.hamr        # 同上，来自宏体的 token 多一段 展开:定义行:定义列
```

### 内建汇编器 + 链接器

支持的范围刚好覆盖 `AsmGen` 会生成的东西：

- **指令**：`mov` / `movzx` / `movsxd` / `lea` / `add` / `sub` / `and` / `or` / `xor` / `cmp` / `test` / `imul` / `idiv` / `neg` / `not` / `shl` / `shr` / `sar` / `inc` / `dec` / `push` / `pop` / `call` / `jmp` / `jcc` / `setcc` / `leave` / `ret` / `nop` / `cdq` / `rep stosb` / `rep movsb` / `rep stosq` / `rep movsq`。
- **指示符**：`.intel_syntax noprefix`、`.text`、`.data`、`.section .rdata`、`.globl`、`.align` / `.balign`、`.asciz` / `.string`、`.byte` / `.long` / `.int` / `.quad`（含标号引用）、`.zero`。
- **链接**：单文件整体汇编（Hamrnux 把所有模块拼成一份 `.s`），固定装入地址 `0x140000000`、不开 ASLR，段序 `.text` → `.idata` → `.rdata` → `.data`。
- **导入**：汇编里出现、但本程序没定义的名字按外部符号处理，逐个从 `msvcrt.dll` 的导入表里取（`printf`、`malloc`、`fopen` 等），并生成 6 字节 `jmp [rip+槽]` thunk 供 `call` 落到。
- **入口**：自动追加 `mainCRTStartup` 桩，用 `__getmainargs` 取 `argc` / `argv`，`call main` 后 `call exit`（用 `exit` 而不是 `ExitProcess`，保证 `stdout` 刷出）。所以 `def:int main(int argc, char** argv)` 在自研后端下同样能拿到命令行参数。
- **错误**：遇到不认识的助记符、指示符或操作数组合会报 `native backend failed: line N: ...` 并退出，不会生成半成品 exe。

编译器的诊断、用法提示、阶段提示全部是**英文**，格式为 `路径:行:列: error: 消息`（无源码可指时用 `note:`）；消息里出现的用户标识符、模块名、类型名、字符串原样保留中文，例如：

```
tests\bad_scope.hamr:8:11: error: undefined identifier "内"
```

## 第一个程序

`tests/hello.hamr`：

```c
// 第一个 Hamrnux 程序
// 中文注释、中文标识符、字符串里的全角标点都应该正常工作

def:int 打招呼()
{
    print("Hello, world!");
    print("你好，Hamrnux！这是一门中文友好的系统级语言。");
    return 0;
}

def:int main()
{
    def:string 名字 = "世界";
    print(名字);
    return 打招呼();
}
```

输出：

```
世界
Hello, world!
你好，Hamrnux！这是一门中文友好的系统级语言。
```

## 当前支持的语法子集

- 声明：`def:类型 名字 = 初值;`、`def:const 类型 名字 = 初值;`、`def:返回类型 函数名(类型 参数, ...) { }`、`def:macro 名字 宏体`
- 模块级变量：`def:int 计数 = 0;`、`def:const int 桶数 = 16;`、`pub def:string 名字 = "Hamrnux";`，初值必须是编译期常量（字面量 / 枚举 / 已定义常量 / 四则与位运算）
- 命令行参数：`def:int main(int 个数, string* 参数)`，`参数[i]` 取第 i 个参数
- 模块：`module 名字;`、`include a.b.c;`、`from a.b include x, y;`、`pub` 导出
- 语句：块、`if` / `else`、`loop:while`、`loop:for (初始化; 条件; 步进)`、`switch`（不穿透，要穿透写 `fallthrough;`）、`break` / `continue`、`return`
- 作用域：块级作用域，内层同名变量遮蔽外层，出块即失效；`loop:for` 的初始化变量只活在循环里
- const：`def:const int 圆周近似 = 3;`，必须初始化；赋值、复合赋值、改字段、取地址、传引用都会报错
- 表达式：算术、比较、逻辑（短路）、位运算、三元、赋值、复合赋值（`+=` 等）、函数调用、`&x` / `*p`
- 指针与引用：`def:int* p = &x;`、`*p = 1;`、`def:void f(int& r)`（只支持一级指针）
- 多段指针链：`p->下一个->值`、`表->头->下一个->值`、`排[k].下一个.值`，中间每段是指向结构体的指针时自动解一层
- 堆与下标：`def:节点* p = new 节点;`、`def:int* 块 = new int[10];`、`delete p;`、`p[i]` 读写、`排[k].字段`、`null`
- 类型定义：`def:struct` / `def:class` / `def:enum`，成员写成 `def:int x;`，用 `甲.x` 读写，结构体可按值拷贝、按值传参、按值返回（返回走 sret，占掉一个寄存器位，实参最多 3 个）
- 成员函数与生命周期：类型体内写 `def:返回类型 名字(参数) { }`，体内用 `self.x` 访问成员；构造函数 `def:类型名(参数)`、析构函数 `def:~类型名()`；`def:类型名 变量(实参);` 构造，出块 / `return` / `break` / `continue` 时按声明逆序析构（RAII）。成员函数显式实参最多 3 个（self 占一个寄存器），返回结构体的成员函数最多 2 个
- 成员对象与拷贝：外层不用写构造 / 析构，成员会按声明顺序自动构造、按逆序自动析构（多层嵌套也行）；`def:T 乙 = 甲;` 和 `甲 = 乙;` 走隐式逐字段拷贝，带生命周期的类型可以按值传参（副本归 callee 析构）、按值返回（sret，返回值临时对象在语句结束析构）
- 成员初始化列表：成员的构造函数要参数时，在构造函数名后面写 `def:外壳(int 一, int 二) : 甲(一), 乙(二), 合计(一 * 二) { }`；列表由构造函数自己在序言里执行（实参能用形参），构造顺序仍按声明顺序，没列出的成员走默认构造，标量成员也能列
- 花括号初始化：`def:点 列 = {5, 6};`（类型有构造函数就用它，没有就按声明顺序逐字段填；成员初始化列表里也能写 `甲{3}`）
- const 成员函数与只读穿透：`def:int 取() const { ... }` 里 `self` 只读、不能调非 const 成员函数；`const 盒* p` / `const int* q` 的 `p.值`、`p->值`、`q[0]` 都写不进去；const 对象不能调非 const 方法
- 自定义拷贝构造：`def:包(const 包& 其他)` 写在类型体里，`def:包 乙 = 甲;`、按值传参、按值返回都改走它 —— 深拷贝就是这么写的（默认仍是逐字段浅拷贝）
- 构造函数重载与委托构造：一个类型可以写多个构造函数，**先按实参个数、再按实参类型**挑（`def:点() / def:点(int) / def:点(string) / def:点(int, int)`）；`def:点(int 宽, int 高) : 点(宽) { }` 把构造交给一参的那个重载，回来再跑本体
- 移动语义：`def:包(包&& 其他)` 是移动构造，`def:包 乙 = move(甲);` / `def:包 乙 = 造();` / 按值传参 / `return` 都改走它（搬指针不复制），`return 局部;` 也会自动搬（局部已经离场），`甲 = move(乙);` 搬完把源整体清零；没写移动构造就照旧拷贝
- 自定义赋值：`def:void operator=(const 包& 其他)` 是拷贝赋值、`def:void operator=(包&& 其他)` 是移动赋值（各最多一个，返回类型必须是 `void`）；`甲 = 乙;` 走拷贝赋值、`甲 = move(乙);` 与 `甲 = 造();` 走移动赋值；没写就还是逐字段浅拷贝，只写移动赋值时左值赋值直接报错；成员类型写了 `operator=`，外层类型的隐式逐字段赋值也会调它
- 结构体引用形参：`def:void 改(点& r)` 直接改调用者那个对象（不拷贝），`const 点& r` 是只读版；`def:void f(点 值)` 仍然拷贝一份
- 指向结构体的指针：`def:节点* p = new 节点;`，`p->字段` 与 `p.字段` 等价，`p == null` 判空，指针可以进函数、可以返回
- 两级指针：`def:int** pp = &p;`、`**pp` 读写、`(*pp)[i]` 继续下标、`def:节点** 桶 = new 节点*[8];` 是「指向节点 的指针」数组（元素 8 字节、不参与构造）；三层及以上报错，层级不匹配（`def:int** pp = p;`）也报 `pointer level mismatch`
- 泛型：`def:struct 向量<T> { ... }`，字段 / 构造 / 析构 / 成员函数里都能用 `T`；用 `def:向量<int> 数();` 拿到单态化后的专用类型（`向量<点>` 这种结构体元素也行，`new 向量<int>()` 也行）；嵌套写 `向量<向量<int> >`
- 字符串内建：`len(s)`、`char_at(s, i)`、`strcmp(a, b)`、`concat(a, b)`、`to_string(n)`、按字节切片 `substr(s, 起, 长)`、写字节 `set_char(s, i, 值)`；`string` 是 `char*`，按字节算，`len("中文")` 是 6
- 进程内建：`exec(命令行)` 交给系统 shell 执行并返回退出码
- 文件内建：`read_file(路径)`（打不开给 `null`）、`write_file(路径, 内容)`（成功 0，失败 -1）
- 内建：`print(字符串)` → `puts`，`print(整数/bool)` → `printf("%d\n")`，`print(指针)` → `printf("%p\n")`
- 类型：`int`、`bool`、`string`、`void`、指向它们的 `T*` / `T&`，以及自定义 struct/class/enum

尚未实现：`&&` 形参扩展到自由函数与成员函数（现在只允许移动构造 / 移动赋值的形参）、`operator=` 之外的运算符重载、虚析构、访问控制（成员函数与成员目前一律可见）、泛型的后续（泛型自由函数、常量模板参数 `array<T, N>`、把 `lib/` 改写成泛型实例）、自举版对泛型、两级指针、成员初始化列表、`new T(实参)`、`delete[]`、const 成员函数与自定义拷贝构造、构造函数重载与委托构造、移动语义与 `operator=` 的支持、结构体 / 带生命周期类型的模块级变量初始化、浮点、三层及以上指针、指针算术（`p + 1`）、`string` 升级成带长度对象（`substr` / `find` / 自动释放）。

## 随手写个结构体

```c
def:struct 点
{
    def:int x;
    def:int y;
}

def:enum 颜色
{
    红, 绿, 蓝
}

def:int main()
{
    def:点 甲;          // 结构体可以先不初始化，自动清零
    甲.x = 3;
    甲.y = 4;

    def:点 乙 = 甲;      // 按值拷贝
    乙.x = 10;

    print(甲.x + 甲.y);  // 7
    print(红);           // 0
    return 0;
}
```

## 随手写个带构造 / 析构的类型

```c
def:struct 计数
{
    def:int 值;

    def:计数(int 初值)        // 构造函数：名字就是类型名，不写返回类型
    {
        self.值 = 初值;
        print(self.值 * 10);  // 构造时打 ×10
    }

    def:~计数()               // 析构函数
    {
        print(self.值 * 100); // 析构时打 ×100
    }

    def:int 加倍()            // 成员函数：self 指当前对象
    {
        return self.值 * 2;
    }
}

def:int main()
{
    {
        def:计数 甲(1);       // 打 10
        print(甲.加倍());     // 2
    }                         // 出块：打 100
    return 0;
}
```

析构在**出块、`return`、`break`、`continue`** 时按声明逆序发生；`return` 会先把返回值存起来再析构，所以析构里的 `print` 不会踩坏返回值。

## 随手写个成员自动构造 / 拷贝的类型

外层**不用**写构造 / 析构，成员会自动构造、自动析构；带生命周期的类型也能按值传参、按值返回：

```c
def:struct 内件
{
    def:int 号;
    def:内件() { self.号 = 7; print(70); }
    def:~内件() { print(700); }
}

def:struct 外壳
{
    def:内件 件;      // 没有构造 / 析构，成员照样自动管理
    def:int 标记;
}

def:int 吃(外壳 份)   // 按值传参：进来的是拷贝构造出的副本，退出时析构
{
    return 份.件.号 + 份.标记;
}

def:int main()
{
    def:外壳 甲;         // 打 70（成员构造）
    print(甲.标记);      // 0
    print(吃(甲));       // 先打 700（形参副本析构），再打 7
    def:外壳 乙 = 甲;    // 隐式拷贝构造，不打 70
    print(乙.件.号);     // 7
    return 0;           // 逆序析构 乙、甲：再打两次 700
}
```

真实输出：`70 / 0 / 700 / 7 / 7 / 700 / 700`。

## 随手写个链表，再拼两个字符串

```c
def:struct 节点 {
    def:int 值;
    def:节点* 下一个;
}

def:int 求和(节点* h) {
    def:int 和 = 0;
    def:节点* 游 = h;
    loop:while (游 != null) {
        和 += 游->值;
        游 = 游->下一个;
    }
    return 和;
}

def:int main() {
    def:节点* a = new 节点;
    a->值 = 1;
    a->下一个 = null;
    def:节点* b = new 节点;
    b->值 = 2;
    b->下一个 = a;
    print(求和(b));
    delete b;
    delete a;

    def:string s = "Hamrnux";
    print(len(s));
    print(concat(s, " 27"));
    print(to_string(1 + 2));
    return 0;
}
```

真实输出：`3 / 7 / Hamrnux 27 / 3`。

## 标准库（`lib/`）

泛型已经能写（`def:struct 向量<T>`），但 `lib/` 这批容器还没改写成泛型实例，所以它们仍是**一个类型一个模块**，编译时加 `-I lib` 就能 `include`。想自己写泛型容器可以照 `tests/泛型.hamr` 里的 `向量<T>` 来：

| 模块 | 内容 |
| --- | --- |
| `lib/向量.hamr` | int 动态数组：`新建` / `加` / `取` / `设` / `长度` / `容量` / `删末` / `清空` / `释放` |
| `lib/栈.hamr` | int 栈：`新建` / `压` / `弹` / `顶` / `空` / `大小` / `释放` |
| `lib/队列.hamr` | int 队列（环形缓冲区）：`新建` / `入` / `出` / `首` / `空` / `大小` / `容量` / `释放` |
| `lib/链表.hamr` | int 单链表：`新建` / `加`（尾插）/ `前插` / `取` / `含` / `长度` / `求和` / `清空` / `释放` |
| `lib/映射.hamr` | string 键 → int 值的哈希表：`新建` / `放` / `取` / `有没有` / `个数` / `容量` / `清空` / `释放`（只增不删） |
| `lib/字符串.hamr` | `找` / `找尾` / `含` / `开头` / `结尾` / `重复` / `分割` |

```c
include 向量;

def:int main()
{
    def:向量* v = 向量.新建();
    def:int i = 0;
    loop:while (i < 5) {
        向量.加(v, i * 10);
        i += 1;
    }
    print(向量.长度(v));        // 5
    print(向量.容量(v));        // 8（4 起步翻倍）
    print(向量.取(v, 3));       // 30
    向量.释放(v);
    return 0;
}
```

编译：`hnxc 程序.hamr -I lib -o 程序.exe`。这些都是普通 Hamrnux 模块，编译器里没有任何针对它们的特例。

`映射` 是 string 键的哈希表，桶里存的是池内下标（不是指针，所以不需要 `节点**`），池满了就翻倍 + 重新散列：

```c
include 映射;

def:int main()
{
    def:映射* m = 映射.新建();
    映射.放(m, "一", 1);
    映射.放(m, "二", 2);
    映射.放(m, "二", 22);        // 同键覆盖，不新增
    print(映射.个数(m));         // 2
    print(映射.取(m, "二"));     // 22
    print(映射.有没有(m, "三"));  // 0
    映射.释放(m);
    return 0;
}
```

键只存指针、不复制内容，所以传进去的字符串要在映射用完之前一直有效（字面量最省心）。

想看点更大的：`tests/符号表.hamr` 是纯 Hamrnux 写的哈希表，`tests/lexer.hamr` 是纯 Hamrnux 写的迷你词法器，`tests/词法库.hamr`、`tests/预处理.hamr`、`tests/模块加载.hamr`、`tests/语法库.hamr`、`tests/代码库.hamr`、`tests/后端库.hamr` 是把编译器自己的词法器、预处理器、模块加载器、语法分析器、代码生成器、汇编器与链接器整个搬到 Hamrnux 里的版本（见下面「自举进度」）。

## 编译器是怎么写出来的

编译器分七块，全部是 Hamrnux 源码，彼此靠 `include` 拼起来：

| 模块 | 行数 | 职责 | 回归比对 |
| --- | --- | --- | --- |
| `tests/词法库.hamr` + `tests/词法.hamr` | 4386 + 34 | 词法分析 | 69 个文件 / 100136 个 token 对基线 |
| `tests/预处理.hamr` | 659 | 无参宏 + 带参宏 | 69 个文件 / 100107 个 token 对基线 |
| `tests/模块加载.hamr` | 313 | 模块解析 / 去重 / 环检测 | 五个固定场景逐字比对 |
| `tests/语法库.hamr` + `tests/语法.hamr` | 2926 + 240 | 递归下降 + S 表达式转储 | 69 个文件 / 1952 行对基线 |
| `tests/代码库.hamr` + `tests/代码.hamr` | 4379 + 1988 | x86-64 汇编生成 + 驱动 | 47 个用例 / 17566 行汇编对基线 |
| `tests/后端库.hamr` | 2005 | 汇编器 + 链接器（`.s` → PE32+ exe） | 编出的 exe 能跑、能自举 |
| `tests/自举.ps1` | — | 自举闭环 | 三代 exe 逐字节相同（固定点） |

词法器覆盖全部规则——UTF-8 BOM、行 / 块注释、续行、全角空格、十进制 / 十六进制 / 二进制 / 浮点字面量与 `u l f` 后缀、字符串全部转义（含 `\xHH`、`\u{XXXX}`）、字符字面量、中文标识符、33 个关键字、全部标点与多字符运算符、`End` 收尾，行列号按码点走。

预处理器覆盖无参宏的完整语义——`def:macro` 在逻辑行上收宏体、从定义点起有效、同名同内容可重定义（并更新定义位置）、同名不同内容报错、`def:macro 甲 甲` 这类自引用靠隐藏集合停下，不递归。

模块加载器覆盖路径解析与依赖图的全部决定——`.` 换算成目录分隔符再加 `.hamr`、先查导入方所在目录再按 `-I` 顺序查、同一模块只加载一次（菱形依赖不重复）、递归加载前查栈做环检测并打印完整链路、`include a.b;` 与 `from a.b include x;` 两种写法都认，`from` 后面那串名字不会被误当成模块名。

语法分析器是完整的递归下降：完整优先级表（`|| && | ^ & == != < > <= >= << >> + - * / %`）、一元与后缀、三元、赋值右结合、`def:` 变量 / 语句 / `loop:while` / `loop:for` / `switch`（默认不穿透、`fallthrough;`）/ `return` / `break` / `continue`、`def:int 名字(…)`、`def:class|struct|enum` 与成员函数、`include` / `from … include …` 两种导入、`&x` 取址与 `p->字段` 链式访问。

AST 不建指针图：Hamrnux 这边没有 `variant` / `vector` / `unique_ptr`，所以改成**按 token 数预分配的节点池 + 下标互指**（`-1` 表示空位），列表（实参、块内语句、形参、字段、方法、枚举项、导入）用节点自带的 `下一个` 字段串成单链。字面量也不复用词法器的结果，解析器自己按进制重算数值、自己解转义和 `\u{XXXX}` 的 UTF-8 编码。

驱动 `tests/语法.hamr` 串的是真正的流水线：DFS 加载模块 → 每个模块先过 `预处理.展开`（所以宏在语法树里已经展开完）→ 解析 → 立即转储 `(program entry …)` 那套 S 表达式，输出与冻结基线逐字节比。


代码生成器 `tests/代码库.hamr` 的骨架：Win64 调用约定（`rcx` / `rdx` / `r8` / `r9` 传参）、`rawSize` / `alignOf`、槽位按声明顺序分配（局部变量先占，临时区叠在它们之上）、`sub rsp, align16(槽数*8 + 临时数*8 + 32)`、字符串池去重后落到 `.section .rdata`、每个函数先取 `ret` 标号再发 `.globl 模块__函数名`。覆盖 **int / bool / string 局部变量、赋值与复合赋值、四则 / 位运算 / 比较 / 短路 `&&` `||` / 一元 `-` `!` `~` / 三元、`if` / `loop:while` / `loop:for` / `break` / `continue` / `return`、`switch`（含 `default` / 枚举常量作 `case` / `fallthrough;`）、`print`、内建函数（`len` / `char_at` / `substr` / `set_char` / `strcmp` / `concat` / `to_string` / `read_file` / `write_file` / `exec`）、字符串与 `null` 的地址比较、用户函数调用（≤4 个实参，引用形参传地址）、结构体（逐字段布局 / 点号路径 / `p->x` / 整体拷贝与清零 / 结构体局部变量）、指针（`&` / `*` / `p[i]` 步长取元素宽度或结构体大小）、多级指针（`int**`、`new T*[n]`、`**pp`）、枚举（当作 int）、堆（`new T` / `new T(实参)` / `new T[n]` 逐元素构造、`delete` / `delete[]`）、sret（结构体按值传参先拷副本再传地址、结构体返回靠隐藏指针拷回）、生命周期（构造 / 析构 / 成员自动构造析构 / 构造重载与委托构造 / 成员初始化列表 / 花括号初始化 / 自定义拷贝构造 / 移动构造与移动赋值 / 自定义 `operator=` / 按声明逆序析构 / `return`、`break`、`continue` 前先析构）、方法调用（隐藏 `self`、`模块.类型__方法` 符号、`self.x` 与 `甲.方法()`、const 成员函数）、模块级变量（`buildTables` 式符号登记、限定名 / 本模块 / `from` 别名 / `include` 导出四条解析路径、`foldConstInt` 常量折叠、`.data` 段 `.align 8` + 初值，结构体只许全零且拒绝带生命周期的类型）、泛型单态化（`向量<int>` 这类实例在解析期造出专用类型，再按专用类型发射方法）**。

## 自举

`tests/自举.ps1` 一条命令验完整条链：

1. `bin/hnxc.exe tests/代码.hamr -I tests -o 代码.exe` —— 现有编译器编出新一代编译器，它 `--asm` 出的汇编与生成它时的那份**逐字节相同**。
2. `代码.exe tests/代码.hamr -I tests -o SR1.exe` —— 新一代用**自己的**后端（`tests/后端库.hamr`：汇编器 + 链接器）把自己编成可执行文件，不碰 `g++`。
3. `SR1.exe --asm tests/代码.hamr -I tests` —— 用它编译自己的源码，输出与生成它时的汇编**逐字节相同**（汇编固定点）。
4. `SR1.exe tests/代码.hamr -I tests -o SR2.exe` —— 再编一次自己，`SR1.exe` 与 `SR2.exe` **逐字节相同**（二进制固定点，451072 字节）。

驱动只有一个：`hnxc <file.hamr> [-o out.exe] [-I dir]... [--asm] [--ast] [--gnu] [--version] [--help]`，默认走自研后端直接写 exe；`--gnu` 才写 `.s` 并用内建 `exec` 调 `g++ -c` / `g++` 链接（对照用，平时不需要）。**发布包和编译器都不需要任何 C/C++ 工具链。**


这一步之前卡住的三个坑（都是搬到 4000 行量级才暴露的）：同名结构体 `现场` 在两个模块里各有一份，旧的全模块线性查找把 `预处理` 的成员读到了 `语法库` 的 `现场` 上；三元表达式在自举版里是独立的 `ternary` 种类、`文本` 为空，`代码库` 却按 `文本 == "?:"` 判断，于是掉进通用二元路径；`生成用户调用` 用函数名反查模块，`模块名.初始化` 这类限定调用会被同名的本模块函数截走。修法是：类型 / 枚举按「本模块 → 导入的 `pub` → `from` 名单」查找，三元按 `种类` 分派，函数符号改成按函数记录查归属模块。

驱动 `tests/代码.hamr` 与语法那件走同一条流水线（DFS 加载 → `预处理.展开` → 解析 → 攒成模块数组），再把模块数组交给 `代码库.初始化` / `代码库.生成`，打印出来的整份汇编与 `hnxc --asm` 逐字节比。

搬生命周期时撞到两处只在「Ada 风格的全局状态」下才会暴露的问题：`布局算` 递归算嵌套结构体时，全局的「当前记录号」（`类录`）被内层递归覆盖，回到外层就把成员记录号写成了 `-1`，于是 `甲.件.号` 报 `incomplete struct type in a member access`——改成进递归前把 `类录` / `类元` / `类元录` 存到局部、递归回来再恢复；临时区里的对象「槽里就是对象本身」，早期直接对它调 `emitDestroyObject`，会把对象头 8 字节当对象地址传给析构函数，改成统一走 `emitDtorCall`（先取地址再调）。两处都是先有 `copy` / `member` 对不上才发现的。

```powershell
.\bin\hnxc.exe --ast tests\hello.hamr
.\bin\hnxc.exe --ast tests\结构体跨模块.hamr -I tests
```

输出长这样（`hello.hamr` 的 `main`）：

```
(func main (ret int) @11:1 (block @12:1 (var string 名字 @13:5 (init (str "世界" @13:21))) (expr @14:5 (call print ((name 名字 @14:11)) @14:5)) (return @15:5 (call 打招呼 () @15:12))))
```

写法是「标签 + 操作数 + 位置」，子节点直接嵌在括号里：`(binary + a b @l:c)`、`(call 名字 (实参…) @l:c)`、`(assign + 左 右 @l:c)`、三元单独标成 `(ternary 条件 真 假 @l:c)`（AST 里它其实是 `Binary` 带 `?:` 运算符），空位统一写 `-`。转储会跑通 69 个源文件、两次输出逐字节相同。

**对拍怎么比**：词法器与预处理器这两件没有「源码切片」能力，一律不拼字符串，把 token 压成指纹再比——

```
行:列|种类|文本字节数|文本校验和          # 和 = (和 * 31 + 字节) % 1000003
行:列|种类|字节数|校验和|展开:定义行:定义列  # 来自宏体展开的 token 多这一段
```

每一样都对着 `tests\期望\基线\` 里冻结下来的基线逐行比（`-Freeze` 可以把当前输出重新记成基线，确认是新行为正确后再用）。语法这一件比的是整份 S 表达式文本，逐行逐字节相同；反例文件（循环包含那三个）只要求拒绝。

```powershell
# 编五个 Hamrnux 版
bin\hnxc.exe tests\词法.hamr     -I tests -o 词法.exe
bin\hnxc.exe tests\预处理.hamr   -I tests -o 预处理.exe
bin\hnxc.exe tests\模块加载.hamr -I tests -o 模块加载.exe
bin\hnxc.exe tests\语法.hamr     -I tests -o 语法.exe
bin\hnxc.exe tests\代码.hamr     -I tests -o 代码.exe

# 对整个 tests 目录对拍
pwsh tests\对拍词法.ps1   -Exe .\词法.exe     -Src tests
pwsh tests\对拍预处理.ps1 -Exe .\预处理.exe   -Src tests
pwsh tests\对拍语法.ps1   -Exe .\语法.exe     -Src tests
pwsh tests\对拍代码.ps1   -Exe .\代码.exe     -Src tests
pwsh tests\对拍诊断.ps1   -Exe .\代码.exe     -Src tests

# 自举闭环：三代汇编一致 + 固定点
pwsh tests\自举.ps1

# 模块加载：看依赖图与环（参数就是被编译的文件 + -I）
.\模块加载.exe tests\chain\甲.hamr -I tests\chain
```

当前结果：**词法 69 个文件 / 100136 个 token、预处理 69 个文件 / 100107 个 token、语法 69 个文件 / 1952 行 S 表达式、代码生成 47 个文件 / 17566 行汇编、诊断 23 个反例，全部与基线逐项一致**（宏展开出来的 token 连「定义在哪个位置」都比；语法树连每个节点的 `@行:列` 都比；汇编连每一条指令、每个槽位偏移、每个 `.L` 标号编号都比）。

模块加载器这样确认：`tests\chain\` 是一组菱形依赖样例（`甲 → 乙、丙；乙、丙 → 丁`），加载顺序为 `甲、乙、丁、丙`、`丁` 只加载一次；环检测链路是 `circular import detected: a.hamr → b.hamr → a.hamr`，自环 `include 自环;` 是 `自环.hamr → 自环.hamr`。

错误文案按英文逐字写死：词法层（`unterminated block comment` / `hex literal has no digits` / `binary literal has no digits` / `invalid character right after a numeric literal` / `unterminated string literal` / `string literal cannot span lines` / `expected 1 to 2 hex digits after \x` / `hex escape is written \u{XXXX}` / `\u{...} is not closed properly` / `unknown escape character \X. supported escapes: …` / `unterminated character literal` / `empty character literal` / `character literal must hold exactly one character …` / `unrecognized character 'X'`）、宏（`macro "名字" is redefined with different content`、`a macro parameter must be an identifier`、`duplicate macro parameter`、`macro argument list is not closed`、`macro "名字" expects N argument(s), but M were given`）、模块加载（`module not found: "x.y" (expected file x/y.hamr; searched directories: …)`）。差别只有前缀：`代码库` 只打 `error: 消息`。

## 诊断对拍

`tests\对拍诊断.ps1` 把 `tests\bad_*.hamr` 全部反例（23 个）喂给编译器，比「同一个文件报几条错误、退出码是不是 1」，结果对着冻结基线。文案格式分两段：`tests\语法库.hamr` / `tests\预处理.hamr` 打 `行:列: error: 消息`，`tests\代码库.hamr` 只打 `error: 消息`。

为了让这 23 个反例条数对得上，代码里补过的语义检查：

- **const 写入**：`代码库` 新增 `局部.是常量` 与 `是常量目标`（只看点号前的根变量），`=` / 复合赋值、`&x`、`delete`、传引用参数四处都拦；`语法库` 早就有的「const 必须初始化」正好把 `bad_const_init` 对上。
- **全角标点**：`词法库` 有一张 34 项的全角表（UTF-8 三字节解码 → 码点 → 名字 + 建议半角），标识符里出现和 token 开头出现分别报 `identifier cannot contain …` 与 `found …; please use the halfwidth "…"`，然后跳过这个字符继续扫。
- **构造函数名**：`语法库` 在 `def:名字(...)` 这条分支上比对类型名，不一致就报 `a constructor must be named after its type: …`。
- **限定调用的可见性**：`代码库` 对 `模块.函数` 先查这个模块是不是被 `include` 进来的（只 `from` 过就报 `is not imported`），再查函数有没有 `pub`（没有就报 `is private in module … and not exported`）。
- **`delete` 非指针**：报 `delete needs a pointer, here it is <类型>`。
- **词法层文案**：未闭合块注释 / 字符串、跨行字符串、`\x` 缺位数、`\u{...}` 写法与未闭合、未知转义、空字符字面量、无法识别字符，都带上 `行:列`；数字后面紧跟标识符报 `invalid character right after a numeric literal`。
- **宏**：重定义消息带上宏名，另加参数表错误（参数不是标识符、参数重名、实参表未闭合、实参个数不符）。
- **模块未找到**：消息后面补 `(expected file x/y.hamr; searched directories: <目录>)`。

## 回归脚本

一条命令跑完整套：正例（编 + 跑 + 比对期望输出）、反例（错误条数 + 退出码）、环检测、AST 转储稳定性、四个对拍（对冻结基线）、自举闭环（三代汇编一致 + 固定点）、驱动链接（编 hello 并跑）、诊断对拍（23 个反例条数对基线）、模块加载器。

```powershell
pwsh -NoProfile -File tests\回归.ps1
```

- 期望输出存在 `tests\期望\<用例名>.txt`，逐个比，改了什么会立刻红。
- `-Update` 把当前输出重新记成期望值（确认是新行为正确后再用）；对拍基线用各自的 `-Freeze` 重记。
- `-SkipNegative` / `-SkipBootstrap` / `-SkipSelfHost` 跳过慢的那部分（对拍要编四次编译器，自举还要把编译器自己编两遍）。
- 当前：86 项全部通过（含自举闭环、驱动链接、23 个反例的诊断对拍、ast dump）；对拍快照：词法 69 文件 / 100136 token、预处理 69 / 100107、语法 69 文件 / 1952 行 S 表达式、代码 47 文件 / 17566 行汇编、自举三代 exe 逐字节相同。

## 随手写个带模块级常量、能收命令行参数的程序

```c
def:struct 节点 {
    def:int 值;
    def:节点* 下一个;
}

def:const int 上限 = 3;      // 模块级常量，所有函数共用
def:int 计数 = 0;            // 模块级变量，函数里可以直接改

def:void 加(节点* 头, int 值) {
    def:节点* n = new 节点;
    n->值 = 值;
    n->下一个 = 头->下一个;
    头->下一个 = n;
    计数 += 1;
}

def:int 求和(节点* 头) {
    def:int 和 = 0;
    def:节点* 游 = 头->下一个;
    loop:while (游 != null) {
        和 += 游->值;
        游 = 游->下一个;
    }
    return 和;
}

def:int main(int 个数, string* 参数) {
    def:节点 头;             // 哑节点
    头.下一个 = null;
    def:int i = 0;
    loop:for (i = 0; i < 上限; i += 1) {
        加(&头, i + 1);
    }
    print(计数);
    print(求和(&头));
    print(头.下一个.下一个.值);   // 多段指针链，逐段自动解引用
    if (个数 > 1) {
        print(参数[1]);           // 第一个命令行参数
    }
    return 0;
}
```

真实输出：`3 / 6 / 2`；带上一个参数运行时是 `3 / 6 / 2 / 你好`。

## 曾经的一个坑：下标里再套下标

`emitAddr(Index)` 早期把基址寄存在 `rdx` 里，然后再求下标表达式；内层下标自己在求值过程中也拿 `rdx` 当暂存，于是内层一算完，外层基址就没了，`add rax, rdx` 加到错误的位置。表现是：

```hamr
表[1].值        // 8，对
表[指[0]].值    // 本该 8，早期版本是 0
```

现在基址改存临时槽（`stashAddr` / `存临时`），`add rax, [rbp - N]` 读回来，字面量下标和嵌套下标走同一条路。代价是含下标的函数栈帧多 8 字节，`tests/下标.hamr` 专门守着这一条。

## 跨模块导入

编译器早期在 `include` 一个声明了结构体 / 枚举的模块时会卡死，`tests/模块导入.hamr` 的汇编也会整体错位，两个毛病同一个根：`语法库.初始化` 每解析一个模块就 `new` 一套全新的 AST 池子、把各类「已用」计数清零，而先前模块留在 `模块数组` 里的下标指向的是新池子，于是链表自环（卡死）或别名到别的节点（汇编错位）。

现在池子按「累加」用：`现场` 多了 `容量` / `串容` 两个字段，`初始化` 只在第一次调用时分配，之后按需 `扩池` / `扩串池` 翻倍并逐个拷过去，各类「已用」计数只增不清。所有模块的 AST 下标因此始终落在同一套池子里。

补上的第二处是符号解析：`模块.函数` 这种限定调用按模块名查符号表，不带前缀的调用取「函数真正被定义的那个模块」来拼符号（`函数所在模块`），所以 `问候()` 在 A 模块调用、定义在 B 模块时，汇编里出现的是 `B__问候`。

`tests/模块导入.hamr` 与 `tests/结构体跨模块.hamr` 现在都进了代码对拍清单，汇编逐字节稳定。

## 已知问题

- 诊断不打印「文件:行:列」前缀：`语法库` / `预处理` 打 `行:列: error: 消息`，`代码库` 只打 `error: 消息`。一次编译只报第一个错误，不像以前那样汇总条数。
- `找全局核` 把 `from` 导入按 `include` 一样处理，`from a include x;` 之后同名但未列进 `x` 的变量也能取到，语义偏宽（限定调用 `模块.函数` 已按 `include` 判定，`from` 之外的模块名会报 `is not imported`）。
- `delete` 按静态类型析构，没有虚析构。
- `--tokens` / `--pp` 不再由 `hnxc` 直接提供，改用分层驱动 `词法.exe` / `预处理.exe`（输出的是「行:列|种类|字节数|校验和」指纹格式，不是给人读的 token 表）。
- 自举件的记号上限是 20 万（`tests/词法.hamr`、`tests/预处理.hamr`、`tests/语法.hamr`、`tests/代码.hamr`）：曾经是 2 万，`tests/代码库.hamr` 一过 2 万 token 就被悄悄截断，表现成「语法对拍到某个函数突然报 `expected "}"`」，现在按 20 万分配。

## 测试用例

| 文件 | 验证内容 | 期望输出 |
| --- | --- | --- |
| `tests/hello.hamr` | 中文标识符、中文字符串、函数调用 | 世界 / Hello, world! / 你好… |
| `tests/fib.hamr` | 递归、循环、变量、表达式 | `88` |
| `tests/switch.hamr` | switch 不穿透 | 一 / 二 / 其他 |
| `tests/fallthrough.hamr` | `fallthrough;` 显式穿透、连续穿透、条件穿透、嵌套 switch 各自独立 | 11 / 1 / 2 / 100 / 15 / 14 / 12 / 8 / 6 / 25 / 1101 / 2000 |
| `tests/loop.hamr` | `loop:for`、`break`、`continue`（含 continue 走步进）、嵌套循环内层 break、空条件 `for(;;)`、switch 里的 break 打外层循环 | 55 / 25 / 5 / 7 / 6 / 4 / 12 / 6 / 3 |
| `tests/scope.hamr` | 块级作用域、内层遮蔽外层、两段循环各自的 `i`、循环体里每轮重新声明 | 100 / 1 / 13 / 0 / 10 / 20 / 7 / 8 |
| `tests/const.hamr` | const 变量读取与运算、const 结构体只读、const 按值传参 | 3 / 12 / 5 / 5 / 11 |
| `tests/raii.hamr` | 构造函数、析构函数、成员函数、`self`、`self.方法()`、出块析构、`return` 前析构、`continue`/`break` 析构、只有析构的类型零初始化 | 10 / 2 / 6 / 24 / 600 / 0 / 1003 / 70 / 700 / 14 / 20 / 2 / 200 / 30 / 300 / 40 / 400 / 99 |
| `tests/member.hamr` | 成员对象的自动构造 / 析构（外层不写构造 / 析构）、两层嵌套、成员构造先于外层、逆序析构 | 70 / 0 / 7 / 700 / 1 / 70 / 3 / 700 |
| `tests/初始化列表.hamr` | 成员初始化列表：两个要参成员各给一套实参、标量成员也列进去、列表写反仍按声明顺序构造、只列一个漏一个（漏的走默认构造）、`new` 出来的对象同样走初始化列表 | 30 / 40 / 12 / 7 / 9 / 400 / 300 / 1 / 10 / 20 / 0 / 200 / 100 / 2 / 60 / 5 / 600 / 3 / 10 / 20 / 0 / 200 / 100 / 4 |
| `tests/堆构造.hamr` | `new 点(7, 8)` 传构造实参、`new 零[3]` 逐个构造 + `delete[] 排;` 逆序析构、`def:点 列 = {5, 6};` 走构造函数的花括号初始化、纯数据结构的花括号逐字段填 | 15 / 900 / 40 / 40 / 40 / 8 / 400 / 400 / 400 / 11 / 7 / 900 |
| `tests/const方法.hamr` | `def:int 取() const` 里只读 self、`const 盒* p` 与 `const int* q` 只读穿透（读得到、写不进去） | 5 / 6 |
| `tests/拷贝构造.hamr` | 自定义拷贝构造 `def:包(const 包& 其他)`：`def:包 乙 = 甲;` 与按值传参都走它，改乙的数据不影响甲（深拷贝） | 999 / 7 / 70 / 999 / 888 / 7 / 888 / 888 |
| `tests/构造重载.hamr` | 一个类型三个构造函数按实参个数挑（零参 / 一参 / 两参）、`def:点(int 宽, int 高) : 点(宽)` 委托构造、成员 `点` 字段默认零参构造、`new 点(9)` 走一参重载 | 200 / 5 / 200 / 300 / 7 / 8 / 100 / 1 / 200 / 9 |
| `tests/构造类型重载.hamr` | 同一类型三个一参构造函数按实参类型分开（`int` / `string` / `点`）、`def:单 丁 = {5}` 花括号走 int 重载、`new 单("堆")` 走 string 重载、委托构造初始化列表按类型挑（`双(int) : 内(数)` 与 `双(string) : 内(字)`）、`def:单 戊(甲)` 单实参同类型走拷贝构造（1/2/3/4 区分 int / string / 点 / 拷贝，5/6 是两个 `双` 的构造） | 20 / 1 / 7 / int / 2 / 0 / 文本 / 3 / 9 / 点 / 21 / 1 / 5 / int / 22 / 2 / 0 / 堆 / 23 / 1 / 5 / 8 / int / 2 / 6 / 0 / 盒 / 24 / 4 / 7 / 拷贝 |
| `tests/结构体引用.hamr` | `def:void 加一(计数& r)` 直接改调用者那个对象（不拷贝、不析构副本）、`def:int 读(const 计数& r)` 只读、两个结构体引用形参 `交换(计数& a, 计数& b)` 真交换、`加一(*p)` 引用指向的对象、`const 计数&` 形参里调 const 方法 | 1 / 1 / 10 / 6 / 6 / 11 / 9 / 6 / 12 / 10 / 6 / 13 |
| `tests/移动语义.hamr` | `def:包(包&& 其他)` 把指针搬走并把源置空、`def:包 乙 = move(甲);` 走移动构造、`def:包 丙 = 乙;` 仍走拷贝构造、`def:包 戊 = 造();` 临时对象自动移动、`收(move(丙))` 按值传参移动（打印 10/20/30 区分三种构造、40 是析构） | 10 / 3 / 30 / 3 / 0 / 20 / 2 / 10 / 30 / 40 / 30 / 40 / 3 / 20 / 1 / 40 / 30 / 1 / 40 / 40 / 40 / 40 / 40 |
| `tests/自定义赋值.hamr` | `def:void operator=(const 缓冲& 其他)` 拷贝赋值、`def:void operator=(缓冲&& 其他)` 移动赋值、`甲 = 乙;` 与 `甲 = move(乙);` 各走一条、`甲 = 造(8);` 临时对象走移动赋值、外层 `壳` 没写 `operator=` 但成员 `缓冲` 写了（隐式赋值调用它）、`return 局部;` 自动走移动构造（1/2/3 = 构造/拷贝构造成/移动构造，4/5 = 拷贝赋值/移动赋值，9 = 析构） | 1 / 1 / 10 / 4 / 4 / 11 / 5 / 4 / 0 / 12 / 1 / 4 / 5 / 13 / 1 / 7 / 1 / 7 / 4 / 7 / 14 / 1 / 3 / 9 / 5 / 9 / 8 / 15 / 8 / 9 / 8 / 9 / 9 / 9 / 9 |
| `tests/copy.hamr` | 隐式拷贝构造、隐式拷贝赋值、按值传参（副本归 callee 析构）、按值返回（sret + 返回值临时对象析构） | 构造 / 1 / 1 / 析构 / 11 / 9 / 构造 / 析构 / 析构 / 5 / 析构 / 析构 / 析构 |
| `tests/macro.hamr` | 无参宏、续行、宏参与运算 | 你好，宏 / 106 / 400 |
| `tests/macro_param.hamr` | 带参宏：单参 / 双参 / 三参、实参含括号内的逗号、宏套宏 | 9 / 49 / 4 / 24 / 9 |
| `tests/string_cmp.hamr` | 字符串内容比较：`==` `!=` `<` `>` `<=` `>=` 走 `strcmp`，与 `null` 比地址 | 1 / 0 / 1 / 0 / 1 / 1 / 1 / 0 / 1 / 0 / match |
| `tests/生命周期堆.hamr` | `new` 带构造的类型（堆上就地构造）、`delete` 先析构再还内存、`if` / `loop:while` 条件里的临时对象在条件求值后析构 | -1 / 5 / 105 / -7×2 … / 777 / 999 |
| `tests/库_向量.hamr` | `lib/向量.hamr` 跨模块使用：加 / 取 / 设 / 删末 / 清空 / 容量翻倍 / 越界夹取 | 10 / 16 / 9 / 0*10 … / 99 / 0 / 81 / 9 / 0 / 16 / 123 |
| `tests/库_栈.hamr` | `lib/栈.hamr`：空栈、压 6 个、弹到空 | 1 / 0 / 6 / 6 / 6 / 5 … / 456 |
| `tests/库_字符串.hamr` | `lib/字符串.hamr`：找 / 找尾 / 含 / 开头 / 结尾 / 重复 / 分割（含空段与无分隔符） | 1 / -1 / 3 / 1 / 0 / 1 / 1 / ababab / 3 / a / b / c / … |
| `tests/库_映射.hamr` | `lib/映射.hamr`：放 / 取 / 同键覆盖 / 有没有 / 增到 43 个触发两次扩容重散列 / 清空 | 0 / 0 / 3 / 2 / 1 / 0 / 3 / 22 / 43 / 64 / 49 / 1521 / 1 / 0 / 0 / 9 / 789 |
| `tests/库_队列.hamr` | `lib/队列.hamr`：空队列、入 20 个触发扩容、环形出队 | 1 / 0 / 8 / 20 / 32 / 1 / 1 / 2 … / 0 / 0 / 654 |
| `tests/库_链表.hamr` | `lib/链表.hamr`：尾插 / 头插 / 按下标取 / 含 / 求和 / 清空后复用 | 0 / 0 / 4 / 0 / 3 / 0 / 1 / 0 / 6 / 0 / 1 / 2 / 3 / 0 / 42 / 321 |
| `tests/pointer.hamr` | 指针读写、引用参数、`+=`、指针比较与返回 | 42 / 7 / 1 / 8 / 9 / 0 / 0 / 1 / 1 / 1 / 1 / Hamrnux |
| `tests/多级指针.hamr` | 两级指针 `int**`：`**pp` 读写、`*pp` 改一级指针、`(*qq)[i]` 继续下标、`new 节点*[8]` 指针数组下 `桶[0].值` 与 `桶[0].下一个.值`、`new int*[3]` 存局部变量地址 | x / *p / **pp = 42 / 改后 x = 7 / 再改后 x = 11 / 数组求和 = 100 / 桶 1,2,2,99,1 / 三个数相加 = 19 / 改后 n = 50 |
| `tests/泛型.hamr` | 泛型结构体 `向量<T>`：int 与结构体两种实例、容量翻倍、构造 / 析构自动调用、`new 向量<int>()` 上堆再 `delete` | 数.长 = 10 / 数.取(3) = 9 / 数.取(9) = 81 / 点表.长 = 2 / 首.x = 3 / 次.y = 20 / 堆上.取(1) = 8 |
| `tests/struct.hamr` | 结构体成员读写、按值拷贝、嵌套结构体、枚举、enum 作 case、class | 7 / 3 / 10 / 4 / 4 / 第一个框 / 0 / 2 / 1 / 1 / 绿 / 99 / 1 / 第一个框 |
| `tests/结构体跨模块.hamr` | 跨模块 `pub` 结构体与枚举 | 33 / 0 / 1 |
| `tests/模块导入.hamr` | include + from + pub + 跨模块调用 | 问候 / 49 / 42 / 问候 |
| `tests/withI.hamr` | `-I` 目录查找 | `81` |
| `tests/bad_fullwidth.hamr` | 全角分号必须报错 | 1 个错误 |
| `tests/bad_macro_recursive.hamr` | 自引用宏不得死循环 | 1 个错误，指向使用处 |
| `tests/bad_private.hamr` | 模块外访问私有函数 | 1 个错误 |
| `tests/bad_noimport.hamr` | 没导入就写限定名 | 1 个错误 |
| `tests/bad_from_only.hamr` | from 不授予限定访问 | 1 个错误 |
| `tests/bad_pointer.hamr` | `&5`、`*整数`、`指针 + 1` | 3 个错误 |
| `tests/bad_ptrtype.hamr` | 指针与 int 互赋 | 1 个错误 |
| `tests/bad_ref.hamr` | 引用参数传常量 | 1 个错误 |
| `tests/sret.hamr` | 结构体按值传参、按值返回（sret）、返回值再作实参、返回结构体的函数用满 3 个实参 | 3 / 5 / 8 / 6 / 12 / 18 / 8 / 16 / 8 / 4 / 7 |
| `tests/bad_struct.hamr` | 无此成员、非结构体用 `.`、print 结构体、类型不匹配 | 4 个错误 |
| `tests/bad_struct_call.hamr` | 结构体实参类型不匹配、结构体返回值赋给 int、结构体返回时实参超过 3 个 | 3 个错误 |
| `tests/bad_struct_self.hamr` | 结构体按值包含自己 | 2 个错误 |
| `tests/bad_fallthrough.hamr` | `fallthrough;` 写在 switch 之外 | 1 个错误 |
| `tests/bad_scope.hamr` | 块里的变量出了块还引用 | 1 个错误 |
| `tests/bad_const.hamr` | 给 const 赋值、复合赋值、取地址、传引用、改 const 结构体字段 | 5 个错误 |
| `tests/bad_const_init.hamr` | const 变量没初始化 | 1 个错误 |
| `tests/bad_lifecycle.hamr` | 有构造函数的类型不写构造、没有的成员函数、在 int 上调用方法 | 3 个错误 |
| `tests/bad_member.hamr` | 成员的构造函数要参数却没写初始化列表 | 1 个错误 |
| `tests/bad_ctor_name.hamr` | 构造函数 / 析构函数的名字不等于类型名 | 2 个错误 |
| `tests/heap.hamr` | 指向结构体的指针、`null`、`new`/`delete`、链表增删查、"释放后置空"、堆数组当栈、结构体数组 `排[k].字段` | 4 / 10 / 1 / 4 / -1 / 1 / 55 / 26 / 60 |
| `tests/string.hamr` | `len` / `char_at` / `strcmp` / `concat` / `to_string`、UTF-8 字节语义、字符串判空、手写哈希与 `重复` | 7 / 0 / 6 / 0 / 1 / 1 / 72 / 228 / 230 / 96354 / 96355 / 语言:中文 / 13 / 3 / 2026 / 4 / -12 / v2026 / ababab / 1 / 1 |
| `tests/symtab.hamr` + `tests/符号表.hamr` | 用 Hamrnux 手写哈希符号表（节点池 + 桶数组 + 冲突计数 + 增删查导），跨模块调用；需 `-I tests` | 4 / 4 / 1 / 22 / 0 / 1 / 0 / 4 / 1 / 61 / 2 / 己0 / 60 / 己1 / 61 / 乙 / 22 / 甲 / 1 / 丁 / 4 |
| `tests/fileio.hamr` | `write_file` / `read_file` 整体读写、读回长度、文件不存在给 `null` | 0 / 20 / 第一行 / 第二行 / （空行）/ 1 / 1 / 0 / a42 |
| `tests/lexer.hamr` | 用 Hamrnux 手写词法器：中文标识符、数字、符号、`//` 与 `/* */` 注释、行号；再写文件读回来扫一遍 | 8 / 3 / 13 / 2 / 6 / 24 / 0 / 105 / 6 / 8 / 3 / 13 / 2 |
| `tests/词法库.hamr` + `tests/词法.hamr` | 词法器（库模块 + 驱动，需 `-I tests`）：注释 / 续行 / 全角空格、数字与后缀、字符串全部转义、字符字面量、中文标识符、关键字、标点；输出 `行:列\|种类\|字节数\|校验和` 供对拍 | 全部用例对基线逐项一致 |
| `tests/预处理.hamr` | 预处理器（无参 + 带参宏，需 `-I tests`，内含词法库）：宏体到逻辑行末、隐藏集合防递归、同名同内容重定义、定义位置随重定义更新 | 全部用例对基线逐项一致 |
| `tests/模块加载.hamr` | 模块加载器（需 `-I tests`，内含词法库）：`.` 转目录、先查导入方目录再查 `-I`、同模块只加载一次、递归前查栈做环检测并打印链路、`from` 后面的名字不当模块名 | 菱形依赖 `甲→乙、丙→丁` 加载顺序 `甲、乙、丁、丙`；环链固定 |
| `tests/语法库.hamr` + `tests/语法.hamr` | 语法分析器（AST 节点池 + 下标互指、单链串列表、自算字面量、完整递归下降、S 表达式转储）；驱动先走 `预处理.展开` 再解析，带 `-I` 与环检测 | 全部用例共 1952 行 S 表达式对基线逐字节一致 |
| `tests/代码库.hamr` + `tests/代码.hamr` | 代码生成器与驱动：槽位按声明顺序分配 + 临时区、字符串池去重、`.L` 标号、`if` / `loop` / `break` / `continue` / `switch` + `fallthrough;` 的标签结构、Win64 传参、十个内建、结构体布局与点号路径、指针与下标、`new` / `delete`、sret、生命周期、方法调用、模块级变量与 `.data` 段、泛型实例；驱动与语法那件同一条流水线 | 47 个用例共 17566 行汇编对基线逐字节一致 |
| `tests/自举.ps1` | 自举闭环：hnxc 编出 `代码.exe` → 它编自己得到 94059 行汇编 → 自己的后端链接成 `SR1.exe` → `SR1.exe` 再编自己 | 三代汇编逐字节相同、两代 exe 逐字节相同 |
| `tests/对拍诊断.ps1` | 23 个 `bad_*.hamr` 反例过编译器，比错误条数与退出码 | 23 个反例条数、退出码与基线全一致 |
| `tests/bad_heap.hamr` | 字符串参与算术、`delete 5`、字符串用 `==` 比内容 | 3 个错误 |
| `tests/全局.hamr` | 模块级常量（含引用前面常量折算）、模块级字符串 / bool / 指针 / 结构体、全局变量在函数里读写、全局结构体字段、全局指针 + 堆数组、模块级常量作 `case` 值 | 16 / 64 / Hamrnux 27 / 1 / -7 / 1 / 0 / 2 / 甲 / 乙 / 100 / 200 / 0 / 7 / 3 / 18 / 1 |
| `tests/跨模块全局.hamr` + `tests/全局库.hamr` | `pub` 全局常量 / 变量跨模块读写、`模块名.变量名` 限定访问、`include` 后按名字直接用；需 `-I tests` | 64 / 0 / 2 / 64 / 全局库 / 7 |
| `tests/全局方法.hamr` | 模块级结构体全局调用自己的成员函数（`全.加(3)`）、方法里改 `self` 字段；相邻 `bool` 字段与 `int` 字段混排的布局 | 3 / 7 / 1 / 1 / 1 / 9 |
| `tests/指针链.hamr` | 多段指针链 `p->下一个->值`、`表->头->下一个->值`、`排[k].下一个.值`、哑节点链表增删 | 3 / 2 / 1 / 6 / 3 / 10 / 30 / 1 |
| `tests/参数.hamr` | `def:int main(int 个数, string* 参数)`：不带参数 / 带一个参数两种运行 | 1 / 程序路径非空；带实参再加一行 工作 |
| `tests/下标.hamr` | 下标里再套下标：`表[指[2]].值`、`段[段[2]]`、`表[取下标()].值`、`表[指[段[1]]].值`、`表[指[i] + 1].值`、另一根指针别名同一块堆 | 20 / 20 / 16 / 10 / 42 / 20 / 9 / 9 |
| `tests/bad_全局.hamr` | 全局初值不是编译期常量、全局结构体写初始化、给全局 const 赋值 / 复合赋值 | 4 个错误 |
| `tests/bad_全局私有.hamr` | 别的模块的私有全局变量 | 1 个错误 |
| `tests/cycle/a.hamr` | 循环导入 | 1 个错误，打印导入链 |





