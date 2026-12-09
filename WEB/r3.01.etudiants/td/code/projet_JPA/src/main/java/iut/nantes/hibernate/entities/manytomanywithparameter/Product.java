package iut.nantes.hibernate.entities.manytomanywithparameter;

public class Product {

    private String nom ;
    private Double prix;
    private Integer quantite ;

    public Product(String nom , Double prix , Integer quantite){
        this.nom = nom;
        this.prix = prix;
        this.quantite = quantite;
    }

}
