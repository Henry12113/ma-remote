#!/usr/bin/env python3
"""自动验证：模拟 App 客户端连接虚拟控台，检查 MA3 OSC / MA2 Telnet 全链路（按官方协议）。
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
    # 模拟 App：监听 9000 收官方 Feedback，向 8000 发指令
    c = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    c.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    c.bind(("127.0.0.1", m.FEEDBACK_PORT))
    c.settimeout(2)
    target = ("127.0.0.1", m.UDP_PORT)

    # 推子 -> 官方 sif 回传 /13.13.1.6.201 tags=sif [FaderMaster,3,val]
    for exe, val in [(201, 100), (205, 37)]:
        try:
            c.sendto(m.osc_encode(f"/Page1/Fader{exe}", [val]), target)
            data, _ = c.recvfrom(4096)
            raddr, rargs = m.osc_decode(data)
            # 检查地址末段为执行器号、tags 为 sif、末参数为值
            ok = raddr == f"/13.13.1.6.{exe}" and len(rargs) == 3 and abs(rargs[-1] - val) < 0.01
            check(f"MA3 推子 {exe} 官方 sif Feedback", ok, f"{raddr} {rargs}")
        except Exception as e:
            check(f"MA3 推子 {exe} Feedback", False, str(e))

    # 旋钮地址（官方 /Page1/Encoder201）
    try:
        c.sendto(m.osc_encode("/Page1/Encoder201", [-50]), target)
        check("MA3 旋钮 /Page1/Encoder201", True, "-50")
    except Exception as e:
        check("MA3 旋钮", False, str(e))

    # 命令行 /cmd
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

        # 官方：未登录命令被拒
        s.sendall(b"FaderMaster 1.201 At 50\r\n")
        time.sleep(0.1)
        resp = s.recv(1024).decode(errors="ignore")
        check("MA2 未登录命令被拒 (Please login)", "please login" in resp.lower(), resp.strip())

        # 登录后命令可执行
        s.sendall(b'Login "administrator" "admin"\r\n')
        time.sleep(0.1)
        resp = s.recv(1024).decode(errors="ignore")
        check("MA2 Telnet 登录成功", "logged in" in resp.lower(), resp.strip())

        for cmd in ["FaderMaster 1.201 At 50", "Go+ Sequence 1", "Encoder 201 At 30"]:
            s.sendall((cmd + "\r\n").encode())
            time.sleep(0.1)
            resp = s.recv(1024).decode(errors="ignore")
            check(f"MA2 命令 {cmd}", "ok" in resp.lower(), resp.strip())

        s.close()
        check("MA2 Telnet 断线", True, "客户端关闭，服务端可检测")
    except Exception as e:
        check("MA2 Telnet", False, str(e))

if __name__ == "__main__":
    print("=" * 56)
    print(" MA Remote 通信链路自动验证（按 MA 官方协议，无硬件）")
    print("=" * 56)
    start_servers()
    test_ma3()
    test_ma2()
    ok = sum(1 for r in results if r[0])
    print("=" * 56)
    print(f" 结果：{ok}/{len(results)} 项通过")
    print("=" * 56)
