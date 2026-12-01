%option noyywrap yylineno nounput noinput

%{
#include <stdio.h>
#include <string.h>
#include "parser.tab.h"
%}

DIGITO      [0-9]
ID          [a-zA-Z_][a-zA-Z0-9_]*

%%

"#include"                  { return INCLUDE; }
"#define"                   { return DEFINE; }
"<"[a-zA-Z0-9_./]+">"       { yylval.str = strdup(yytext); return LIBRERIA; }

"int"                       { return INT; }
"double"                    { return DOUBLE; }
"const"                     { return CONST; }
"main"                      { return MAIN; }
"return"                    { return RETURN; }

{DIGITO}+"."{DIGITO}+       { return NUM_REAL; }
{DIGITO}+                   { return NUM_ENTERO; }
\"([^\\\"\n]|\\.)*\"        { return CADENA; }
{ID}                        { yylval.str = strdup(yytext); return ID; }

"+"|"-"|"*"|"/"|"="         { return yytext[0]; }
"("|")"|"{"|"}"|";"|","     { return yytext[0]; }

[ \t\r\n]+                  { /* ignorar espacios */ }

.                           { printf("Error lexico en linea %d: caracter no reconocido '%s'\n", yylineno, yytext); }

%%
