import subprocess
import os

env = os.environ.copy()
env['PATH'] = r'C:\Qt\Tools\mingw1310_64\bin;C:\Qt\6.11.1\mingw_64\bin;' + env.get('PATH', '')

try:
    res = subprocess.run([r'C:\Users\HP\OneDrive\Desktop\Programming\CG_lab\FPSv11\qt project\FPSLabGame.exe'], 
                         env=env, 
                         capture_output=True, 
                         text=True, 
                         timeout=4)
    print('STDOUT:', res.stdout)
    print('STDERR:', res.stderr)
    print('RETURNCODE:', res.returncode)
except subprocess.TimeoutExpired:
    print('GAME RUNNING FINE (Timeout as expected because window opened)!')
except Exception as e:
    print('EXCEPTION:', e)
