# WLST offline : domaine de developpement Forms 14.1.2 (un seul serveur : AdminServer)
# Modeles : WebLogic de base + "Oracle Forms Development" (JRF restreint, sans RCU)
import os

domainHome = 'C:/Oracle/Middleware/user_projects/domains/forms_domain'
javaHome   = 'C:/Java/jdk-21'
adminPwd   = os.environ.get('WLS_ADMIN_PWD')

selectTemplate('Basic WebLogic Server Domain')
selectTemplate('Oracle Forms Development')
loadTemplates()

cd('/Security/base_domain/User/weblogic')
cmo.setPassword(adminPwd)

cd('/Servers/AdminServer')
set('ListenPort', 7001)

# AdminServer der Maschine zuordnen, auf der die Forms-Instanz forms1 liegt
# (sonst liefert der Forms-Servlet keinen Instanznamen -> FRM-93500)
assign('Server', 'AdminServer', 'Machine', 'AdminServerMachine')

setOption('ServerStartMode', 'dev')
setOption('JavaHome', javaHome)
setOption('OverwriteDomain', 'true')
setOption('DomainName', 'forms_domain')

writeDomain(domainHome)
closeTemplate()
print('DOMAIN_CREATED ' + domainHome)
exit()
