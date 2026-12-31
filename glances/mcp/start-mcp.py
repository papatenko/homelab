"""Start the Glances MCP collector only when MCP and a password hash are available."""

from configparser import ConfigParser, Error
import os

from glances.outputs.glances_mcp import MCP_AVAILABLE
from glances.security import is_password_hash

CONFIG_FILE = '/etc/glances/glances.conf'

config = ConfigParser(interpolation=None)
try:
    config.read(CONFIG_FILE)
    protected = is_password_hash(config.get('outputs', 'password', fallback='').strip())
except Error:
    protected = False
if not (protected and MCP_AVAILABLE):
    raise SystemExit('MCP requires its dependency and a valid Glances password hash')

os.execvp('glances', [
    'glances', '-s', '-C', CONFIG_FILE, '-B', '0.0.0.0', '--enable-mcp',
    '--disable-plugin', 'all', '--enable-plugin', 'cpu,mem,load',
    '--disable-webui', '--no-api-doc', '--disable-autodiscover', '--disable-config-exec',
])
