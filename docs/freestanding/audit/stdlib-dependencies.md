# Biblioteca

std/os/net.blood e std/rt/blocking.blood contêm referências a pthread.
O compilador hospedeiro pode utilizar serviços do sistema. O ELF de teste
só recebe a função escalar. O teste negativo usa std.os.args com std.sys.Env
para verificar que o serviço não atravessa a fronteira.
