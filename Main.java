public class Main {
    public static void main(String[] args) {
        Aluno aluno1 = new Aluno("Maria Clara", "2024001", 8.5, 7.0);
        Aluno aluno2 = new Aluno("Bruno Costa", "2024002", 4.0, 5.5);
        Aluno aluno3 = new Aluno("Carlos Eduardo", "2024003");

        aluno3.setNota1(9.0);
        aluno3.setNota2(8.0);

        aluno1.exibirInfo();
        aluno2.exibirInfo();
        aluno3.exibirInfo();
        
        Aluno[] listaDeAlunos = {aluno1, aluno2, aluno3};

        for (Aluno aluno : listaDeAlunos) {
            if (aluno.calcularMedia() >= 6.0) {
                System.out.printf("O aluno %s está aprovado com média %.1f.\n", aluno.getNome(), aluno.calcularMedia());
            } else {
                System.out.printf("O aluno %s está reprovado com média %.1f.\n", aluno.getNome(), aluno.calcularMedia());
            }
        }
        
        System.out.println("\n--------------------------------------");
        System.out.println("Total de alunos cadastrados: " + Aluno.getTotalAlunos());
        System.out.println("--------------------------------------");
    }
}