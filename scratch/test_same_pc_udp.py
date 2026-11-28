import socket
import json

s1 = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
s1.bind(('127.0.0.1', 45454))
s2 = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
s2.bind(('127.0.0.1', 45460))

# s2 sends join_req to s1
s2.sendto(json.dumps({'type': 'join_req', 'name': 'Survivor'}).encode(), ('127.0.0.1', 45454))
data, addr = s1.recvfrom(1024)
print('Host received:', data.decode(), 'from', addr)

# s1 sends join_ack to s2
s1.sendto(json.dumps({'type': 'join_ack', 'yourId': 2, 'code': '1234'}).encode(), addr)
data2, addr2 = s2.recvfrom(1024)
print('Client received:', data2.decode(), 'from', addr2)

s1.close()
s2.close()
print('SINGLE-PC MULTIPLAYER UDP LOOPBACK VERIFIED!')
