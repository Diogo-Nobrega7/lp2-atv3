public class Aluno {
    private String nome;
    private String matricula;
    private double nota1;
    private double nota2;

    private static int totalAlunos = 0;

    public Aluno(String nome, String matricula, double nota1, double nota2) {
        this.nome = nome;
        this.matricula = matricula;
        this.setNota1(nota1);
        this.setNota2(nota2);
        totalAlunos++;
    }

    public Aluno(String nome, String matricula) {
        this.nome = nome;
        this.matricula = matricula;
        this.nota1 = 0.0;
        this.nota2 = 0.0;
        totalAlunos++;
    }

    public String getNome() {
        return this.nome;
    }

    public void setNota1(double nota) {
        if (nota >= 0.0 && nota <= 10.0) {
            this.nota1 = nota;
        } else {
            System.out.println("A nota 1 deve estar entre 0 e 10");
        }
    }

    public void setNota2(double nota) {
        if (nota >= 0.0 && nota <= 10.0) {
            this.nota2 = nota;
        } else {
            System.out.println("A nota 2 deve estar entre 0.0 e 10.0.");
        }
    }

    public double calcularMedia() {
        return (this.nota1 + this.nota2) / 2.0;
    }

    public void exibirInfo() {
        System.out.println("--------------------------------------");
        System.out.println("Nome: " + this.nome);
        System.out.println("Matrícula: " + this.matricula);
        System.out.printf("Nota 1: %.1f\n", this.nota1);
        System.out.printf("Nota 2: %.1f\n", this.nota2);
        System.out.printf("Média: %.1f\n", this.calcularMedia());
    }

    public static int getTotalAlunos() {
        return totalAlunos;
    }
}

