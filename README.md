# SlimC Compiler

Compilador ligero para un subconjunto de C, hecho con Flex y Bison.
Hace análisis léxico, sintáctico y semántico.

## Compilar

```
bison -d parser.y
flex lexer.l
gcc parser.tab.c lex.yy.c -o slimc
```

## Usar

```
./slimc archivo.c
```
