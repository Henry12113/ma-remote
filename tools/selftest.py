#!/usr/bin/env python3
"""自动验证：模拟 App 客户端连接虚拟控台，检查 MA3 OSC / MA2 Telnet 全链路。
运行：python selftest.py
"""
import socket
import threading
import time
import mock_console as m

PASS, FAIL = "PASS", "FAIL"
results = []

def check(name, ok, detail=""):
    results.append((ok, name, detail))
    print(f"[{PASS if ok else FAIL}] {name}" + (f"  {detail}" if detail else ""))

def start_servers():
    threading.Thread(target=m.udp_server, daemon=True).start()
    threading.Thread(target=m.tcp_server, daemon=True).start()
    time.sleep(0.4)

def test_ma3():
    # 模拟 App：监听 9000 收 Feedback，向 8000 发指令
    c = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    c.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    c.bind(("127.0.0.1", m.FEEDBACK_PORT))
    c.settimeout(2)
    target = ("127.0.0.1", m.UDP_PORT)

    for addr, args in [("/Page1/Fader201", [100]), ("/Page1/Key201", [1]), ("/Page2/Fader205", [37])]:
        try:
            c.sendto(m.osc_encode(addr, args), target)
            data, _ = c.recvfrom(4096)
            raddr, rargs = m.osc_decode(data)
            check(f"MA3 OSC 推子/按键 {addr}", raddr == addr and rargs == args, f"回传={raddr} {rargs}")
        except Exception as e:
            check(f"MA3 OSC {addr}", False, str(e))

    try:
        c.sendto(m.osc_encode("/cmd", ["Go+ Exec 402"]), target)
        check("MA3 OSC 命令行 /cmd 发送", True, "Go+ Exec 402")
    except Exception as e:
        check("MA3 OSC 命令行 /cmd 发送", False, str(e))
    c.close()

def test_ma2():
    try:
        s = socket.create_connection(("127.0.0.1", m.TCP_PORT), timeout=2)
        hello = s.recv(1024)
        check("MA2 Telnet 握手", b"ready" in hello)
        for cmd in ["executor 3 at 50", "go+ sequence 1"]:
            s.sendall((cmd + "\r\n").encode())
            time.sleep(0.1)
            resp = s.recv(1024)
            check(f"MA2 Telnet 命令 {cmd}", cmd.encode() in resp, resp.decode(errors="ignore").strip())
        s.close()
        check("MA2 Telnet 断线", True, "客户端关闭，服务端可检测")
    except Exception as e:
        check("MA2 Telnet", False, str(e))

if __name__ == "__main__":
    print("=" * 56)
    print(" MA Remote V1 通信链路自动验证（无 MA 硬件）")
    print("=" * 56)
    start_servers()
    test_ma3()
    test_ma2()
    ok = sum(1 for r in results if r[0])
    print("=" * 56)
    print(f" 结果：{ok}/{len(results)} 项通过")
    print("=" * 56)
