package iut.nantes.hibernate.entities.manytomany;

import jakarta.persistence.*;

import java.util.HashSet;
import java.util.Set;

@Entity
@Table(name = "iut.nantes.hibernate.entities.manytomany.Product" )
public class Product {

    private String nom ;
    private Double prix ;
    private Integer quantite ;

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Integer id;

    @ManyToMany
   /* @JoinTable(
            name = "produit",
            joinColumns = @JoinColumn(name = "id"),
            inverseJoinColumns = @JoinColumn(name = "user")
    )*/
    private Set<User> users = new HashSet<>();

    public Product(String nom , Double prix, Integer quantite ){
        this.nom=nom;
        this.prix=prix;
        this.quantite=quantite;
    }

    public void addUser(User user){
        users.add(user);
        user.getProducts().add(this);

    }
    public  String getName() {return nom;}
    public  Double getPrice(){return prix;}
    public  Integer getId(){return this.id;}
    public Set<User> getUsers(){
        return users;
    }

}